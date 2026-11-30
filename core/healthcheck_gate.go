package core

import (
	"context"
	"sync"
	"sync/atomic"
	"time"

	"github.com/metacubex/mihomo/config"
)

const (
	healthProbeConcurrency    = 2
	healthProbePauseHeadroom  = 4 << 20
	healthProbeResumeHeadroom = 5 << 20
	healthProbeRetryInterval  = 2 * time.Second
	healthProbeWaitBudget     = 30 * time.Second
)

var cancelHealthChecksForReload = func(*config.Config) {}

type healthProbeGate struct {
	slots    slots
	shared   slots
	headroom func() uint64
	record   func(event string, headroom uint64)
	active   atomic.Int32
	peak     atomic.Int32

	mu     sync.Mutex
	paused bool
	retry  chan struct{}
}

func newHealthProbeGate(headroom func() uint64, record func(string, uint64)) *healthProbeGate {
	return &healthProbeGate{
		slots:    make(slots, healthProbeConcurrency),
		headroom: headroom,
		record:   record,
	}
}

func (g *healthProbeGate) newRound() func(context.Context) func() {
	waitRemaining := healthProbeWaitBudget
	return func(ctx context.Context) func() {
		for g.slots.acquire(ctx) {
			if ctx.Err() != nil {
				g.slots.release()
				return nil
			}
			retry := g.waitForMemory()
			if retry == nil {
				if !g.tryShared() {
					g.slots.release()
					timer := time.NewTimer(100 * time.Millisecond)
					select {
					case <-timer.C:
					case <-ctx.Done():
						timer.Stop()
						return nil
					}
					continue
				}
				active := g.active.Add(1)
				for peak := g.peak.Load(); active > peak; peak = g.peak.Load() {
					if g.peak.CompareAndSwap(peak, active) {
						break
					}
				}
				return func() {
					g.active.Add(-1)
					if g.shared != nil {
						g.shared.release()
					}
					g.slots.release()
				}
			}
			g.slots.release()

			start := time.Now()
			wait, cancel := context.WithTimeout(ctx, waitRemaining)
			select {
			case <-retry:
			case <-wait.Done():
			}
			cancel()
			waitRemaining -= time.Since(start)
			if ctx.Err() != nil {
				return nil
			}
			if waitRemaining <= 0 {
				g.record("health_wait_expired", g.headroom())
				return nil
			}
		}
		return nil
	}
}

func (g *healthProbeGate) tryShared() bool {
	if g.shared == nil {
		return true
	}
	if manualDelayWaiting.Load() > 0 {
		return false
	}
	select {
	case g.shared <- struct{}{}:
		return true
	default:
		return false
	}
}

func (g *healthProbeGate) waitForMemory() <-chan struct{} {
	g.mu.Lock()
	defer g.mu.Unlock()
	if g.retry != nil {
		return g.retry
	}

	headroom := g.headroom()
	if !g.paused && headroom >= healthProbePauseHeadroom {
		return nil
	}
	if g.paused && headroom >= healthProbeResumeHeadroom {
		g.paused = false
		g.record("health_resumed", headroom)
		return nil
	}
	if !g.paused {
		g.paused = true
		g.record("health_paused", headroom)
	}
	g.retry = make(chan struct{})
	time.AfterFunc(healthProbeRetryInterval, func() {
		g.mu.Lock()
		defer g.mu.Unlock()
		close(g.retry)
		g.retry = nil
	})
	return g.retry
}
