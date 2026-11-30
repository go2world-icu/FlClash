package core

import (
	"context"
	"sync/atomic"
	"time"
)

var (
	observeDelayMemory func() func()
	delayMemoryPaused  func() bool
	manualDelayWaiting atomic.Int32
)

func delayTestAdmissionError() error {
	if delayMemoryPaused != nil && delayMemoryPaused() {
		return &MethodError{Code: "delay_memory_paused", Message: "Delay testing is paused by PacketTunnel memory pressure"}
	}
	return nil
}

func beginManualDelayTest(timeout time.Duration) (finish func(), err error) {
	manualDelayWaiting.Add(1)
	acquired := delayTestSlots.acquireWithin(context.Background(), timeout)
	manualDelayWaiting.Add(-1)
	if !acquired {
		return nil, nil
	}
	defer func() {
		if finish == nil {
			delayTestSlots.release()
		}
	}()
	if err := delayTestAdmissionError(); err != nil {
		return nil, err
	}
	if observeDelayMemory != nil {
		if done := observeDelayMemory(); done != nil {
			return func() {
				defer delayTestSlots.release()
				done()
			}, nil
		}
	}
	return delayTestSlots.release, nil
}
