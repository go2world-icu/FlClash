//go:build ios && cgo

package core

import (
	"github.com/metacubex/mihomo/adapter/provider"
	"github.com/metacubex/mihomo/config"
	"github.com/metacubex/mihomo/tunnel"
)

var iosHealthProbeGate *healthProbeGate

func init() {
	iosHealthProbeGate = newHealthProbeGate(iosHealthHeadroom, recordHealthProbeGate)
	iosHealthProbeGate.shared = delayTestSlots
	delayMemoryPaused = iosProbePaused
	provider.NewHealthProbeAdmission = func() provider.HealthProbeAdmission {
		return iosHealthProbeGate.newRound()
	}
	cancelHealthChecksForReload = cancelPreviousHealthChecks
}

func cancelPreviousHealthChecks(next *config.Config) {
	cancelled := 0
	for name, previous := range tunnel.ProvidersSnapshot() {
		if previous == next.Providers[name] {
			continue
		}
		if source, ok := previous.(interface{ CancelHealthChecks() }); ok {
			source.CancelHealthChecks()
			cancelled++
		}
	}
	if cancelled != 0 {
		recordHealthCheckReload(cancelled)
	}
}
