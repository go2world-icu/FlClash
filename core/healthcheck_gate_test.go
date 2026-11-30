package core

import (
	"context"
	"slices"
	"sync/atomic"
	"testing"
	"testing/synctest"
	"time"
)

func TestHealthProbeGateSharesSlotsAndCancelsWait(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		gate := newHealthProbeGate(func() uint64 { return 10 << 20 }, func(string, uint64) {})
		first := gate.newRound()(t.Context())
		second := gate.newRound()(t.Context())
		ctx, cancel := context.WithCancel(t.Context())
		result := make(chan func(), 1)
		go func() { result <- gate.newRound()(ctx) }()
		synctest.Wait()
		if len(result) != 0 || gate.active.Load() != 2 {
			t.Fatal("third probe started with both slots occupied")
		}

		cancel()
		if release := <-result; release != nil {
			t.Fatal("cancelled probe acquired a slot")
		}
		first()
		third := gate.newRound()(t.Context())
		third()
		second()
		if gate.active.Load() != 0 || gate.peak.Load() != 2 {
			t.Fatal("probe slots were leaked or the global limit was exceeded")
		}
	})
}

func TestHealthProbeGateResumesSameRoundWithHysteresis(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		var headroom atomic.Uint64
		headroom.Store(healthProbePauseHeadroom - 1)
		var events []string
		gate := newHealthProbeGate(headroom.Load, func(event string, _ uint64) {
			events = append(events, event)
		})
		admit := gate.newRound()
		result := make(chan func(), 1)
		go func() { result <- admit(t.Context()) }()
		synctest.Wait()
		if len(result) != 0 || len(gate.slots) != 0 {
			t.Fatal("paused probe ran or held a slot")
		}
		headroom.Store(healthProbeResumeHeadroom - 1)
		time.Sleep(2 * healthProbeRetryInterval)
		synctest.Wait()
		if len(result) != 0 {
			t.Fatal("probe resumed before reaching the recovery threshold")
		}

		headroom.Store(healthProbeResumeHeadroom)
		release := <-result
		if release == nil {
			t.Fatal("original round did not resume")
		}
		release()
		if want := []string{"health_paused", "health_resumed"}; !slices.Equal(events, want) {
			t.Fatalf("events = %v, want %v", events, want)
		}
	})
}

func TestHealthProbeGateBoundsCumulativePressureWait(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		var headroom atomic.Uint64
		var events []string
		gate := newHealthProbeGate(headroom.Load, func(event string, _ uint64) {
			events = append(events, event)
		})
		admit := gate.newRound()
		start := time.Now()
		go func() {
			time.Sleep(22 * time.Second)
			headroom.Store(healthProbeResumeHeadroom)
		}()
		release := admit(t.Context())
		if release == nil {
			t.Fatal("first probe did not recover within the budget")
		}
		release()
		headroom.Store(0)
		if release := admit(t.Context()); release != nil {
			t.Fatal("second probe started without memory headroom")
		}
		if elapsed := time.Since(start); elapsed != healthProbeWaitBudget {
			t.Errorf("cumulative wait = %v, want %v", elapsed, healthProbeWaitBudget)
		}
		if want := []string{"health_paused", "health_resumed", "health_paused", "health_wait_expired"}; !slices.Equal(events, want) {
			t.Fatalf("events = %v, want %v", events, want)
		}
	})
}

func TestHealthProbeGateCancelsDuringMemoryPause(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		var events []string
		gate := newHealthProbeGate(func() uint64 { return 0 }, func(event string, _ uint64) {
			events = append(events, event)
		})
		ctx, cancel := context.WithCancel(t.Context())
		result := make(chan func(), 1)
		go func() { result <- gate.newRound()(ctx) }()
		synctest.Wait()
		cancel()
		if release := <-result; release != nil {
			t.Fatal("cancelled round dispatched a probe")
		}
		if !slices.Equal(events, []string{"health_paused"}) || len(gate.slots) != 0 {
			t.Fatalf("cancelled round left the wrong state: %v", events)
		}
	})
}

func TestHealthProbeGateReservesCapacityForManualTests(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		gate := newHealthProbeGate(func() uint64 { return 10 << 20 }, func(string, uint64) {})
		gate.shared = make(slots, 1)
		if !gate.shared.acquire(t.Context()) {
			t.Fatal("could not fill the shared slot")
		}
		manualDelayWaiting.Add(1)
		result := make(chan func(), 1)
		go func() { result <- gate.newRound()(t.Context()) }()
		synctest.Wait()
		gate.shared.release()
		time.Sleep(200 * time.Millisecond)
		if len(result) != 0 || len(gate.slots) != 0 {
			t.Error("background work ran or held a slot while a manual test was waiting")
		}
		manualDelayWaiting.Add(-1)
		if release := <-result; release != nil {
			release()
		} else {
			t.Fatal("background work did not resume after the manual test")
		}
		if len(gate.shared) != 0 {
			t.Fatal("background work leaked the shared slot")
		}
	})
}
