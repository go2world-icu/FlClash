//go:build ios && cgo

package core

import (
	"context"
	"os"
	"runtime/debug"
	"runtime/metrics"
	"sync"
	"time"

	"github.com/klauspost/compress/zstd"
	"github.com/metacubex/mihomo/component/resource"
	"github.com/metacubex/mihomo/tunnel"
	"github.com/metacubex/mihomo/tunnel/statistic"
)

const (
	memoryReserve        = 4 << 20
	probePauseFootprint  = 42_500_000
	probeResumeFootprint = 41_000_000
)

var iosMemory struct {
	sync.Mutex
	cancel              context.CancelFunc
	done                chan struct{}
	updated             time.Time
	footprint, headroom uint64
	paused              bool
	reserved            uint64
	releasing           bool
	lastRelease         time.Time
	nextConnection      time.Time
}

var iosTCPFlows = make(slots, 416)
var iosUDPFlows = make(slots, 128)

func init() {
	tunnel.AdmitFlow = admitIOSFlow
	resource.AdmitRefreshParse = reserveIOSProviderBuild
	reserveConfigReload = reserveIOSReload
	publishConfigReload = publishIOSReload
}

func readIOSMemoryLocked(now time.Time) {
	if now.Sub(iosMemory.updated) < 250*time.Millisecond {
		return
	}
	iosMemory.updated = now
	iosMemory.footprint = tunnelFootprint()
	iosMemory.headroom = tunnelAvailableMemory()
	if iosMemory.footprint == 0 {
		return
	}
	if iosMemory.paused {
		iosMemory.paused = iosMemory.footprint > probeResumeFootprint || iosMemory.headroom < 5<<20
	} else {
		iosMemory.paused = iosMemory.footprint >= probePauseFootprint || iosMemory.headroom < memoryReserve
	}
}

func iosProbePaused() bool {
	iosMemory.Lock()
	defer iosMemory.Unlock()
	readIOSMemoryLocked(time.Now())
	return iosMemory.paused
}

func iosHealthHeadroom() uint64 {
	if iosProbePaused() {
		return 0
	}
	return tunnelAvailableMemory()
}

func admitIOSFlow(network string) func() {
	flows := iosTCPFlows
	if network == "udp" {
		flows = iosUDPFlows
	}
	select {
	case flows <- struct{}{}:
	default:
		return nil
	}
	release := flows.release
	if network == "udp" {
		return release
	}
	iosMemory.Lock()
	now := time.Now()
	readIOSMemoryLocked(now)
	var wait time.Duration
	if iosMemory.footprint >= 45<<20 || iosMemory.footprint > 0 && iosMemory.headroom < 3<<20 {
		at := now
		if iosMemory.nextConnection.After(at) {
			at = iosMemory.nextConnection
		}
		wait = at.Sub(now)
		if wait <= 500*time.Millisecond {
			iosMemory.nextConnection = at.Add(50 * time.Millisecond)
		}
	}
	iosMemory.Unlock()
	if wait > 500*time.Millisecond {
		release()
		return nil
	}
	if wait > 0 {
		time.Sleep(wait)
	}
	return release
}

func reserveIOSMemory(needed uint64, code string) (func(), error) {
	iosMemory.Lock()
	defer iosMemory.Unlock()
	readIOSMemoryLocked(time.Now())
	if iosMemory.footprint > 0 && iosMemory.headroom < memoryReserve+iosMemory.reserved+needed {
		return nil, &MethodError{
			Code:    code,
			Message: "PacketTunnel has insufficient memory for this operation",
			Details: map[string]uint64{"availableBytes": iosMemory.headroom, "neededBytes": memoryReserve + iosMemory.reserved + needed},
		}
	}
	iosMemory.reserved += needed
	return func() {
		iosMemory.Lock()
		iosMemory.reserved -= needed
		iosMemory.updated = time.Time{}
		iosMemory.Unlock()
	}, nil
}

func reserveIOSReload(params *SetupParams) (func(), error) {
	path := setupConfigPathForPlatform(runningConfigPath(), params.IOSSnapshot)
	size := uint64(0)
	if params.Base != nil {
		path = params.Base.Path
		size = uint64(len(params.Base.Overlay))
	}
	if info, err := os.Stat(path); err == nil {
		size += uint64(info.Size())
	}
	return reserveIOSMemory((2<<20)+4*size, "config_setup_memory")
}

func publishIOSReload(params *SetupParams) error {
	if params.Base == nil && params.IOSSnapshot != "" {
		return os.Rename(params.IOSSnapshot, runningConfigPath())
	}
	return nil
}

func reserveIOSProviderBuild(payload []byte) (func(), error) {
	needed := (2 << 20) + 6*uint64(len(payload))
	var header zstd.Header
	if header.Decode(payload) == nil {
		needed += header.WindowSize
	}
	return reserveIOSMemory(needed, "provider_update_memory")
}

func releaseIOSMemory() {
	iosMemory.Lock()
	now := time.Now()
	if iosMemory.releasing || now.Sub(iosMemory.lastRelease) < 10*time.Second {
		iosMemory.Unlock()
		return
	}
	iosMemory.lastRelease = now
	iosMemory.releasing = true
	iosMemory.Unlock()
	debug.FreeOSMemory()
	iosMemory.Lock()
	iosMemory.releasing = false
	iosMemory.updated = time.Time{}
	iosMemory.Unlock()
}

func startIOSMemoryPolicy() {
	stopIOSMemoryPolicy()
	ctx, cancel := context.WithCancel(context.Background())
	done := make(chan struct{})
	iosMemory.Lock()
	iosMemory.cancel = cancel
	iosMemory.done = done
	iosMemory.lastRelease = time.Time{}
	iosMemory.updated = time.Time{}
	iosMemory.nextConnection = time.Time{}
	iosMemory.paused = false
	iosMemory.Unlock()
	go func() {
		defer close(done)
		timer := time.NewTicker(2 * time.Second)
		defer timer.Stop()
		lastTrafficAt := time.Now()
		up, down := statistic.DefaultManager.Total()
		releasedWhileIdle := false
		sample := []metrics.Sample{{Name: "/memory/classes/heap/free:bytes"}}
		for {
			select {
			case <-ctx.Done():
				return
			case now := <-timer.C:
				nextUp, nextDown := statistic.DefaultManager.Total()
				if nextUp != up || nextDown != down {
					up, down = nextUp, nextDown
					lastTrafficAt, releasedWhileIdle = now, false
				}
				if iosProbePaused() {
					releaseIOSMemory()
				} else if !releasedWhileIdle && now.Sub(lastTrafficAt) >= 30*time.Second {
					metrics.Read(sample)
					if sample[0].Value.Uint64() >= 512<<10 {
						releaseIOSMemory()
						releasedWhileIdle = true
					}
				}
			}
		}
	}()
}

func stopIOSMemoryPolicy() {
	iosMemory.Lock()
	cancel, done := iosMemory.cancel, iosMemory.done
	iosMemory.Unlock()
	if cancel != nil {
		cancel()
		<-done
	}
}
