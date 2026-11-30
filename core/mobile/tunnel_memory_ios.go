//go:build ios && cgo

package mobile

import "core"

func StartTunnelMemoryDiagnostics(homeDir string) {
	core.StartTunnelMemoryDiagnostics(homeDir)
}

func RecordTunnelMemoryEvent(event string) {
	core.RecordTunnelMemoryEvent(event)
}

func StopTunnelMemoryDiagnostics(event string) {
	core.StopTunnelMemoryDiagnostics(event)
}
