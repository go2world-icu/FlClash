//go:build ios && cgo

package core

/*
#include <mach/mach.h>
#include <os/proc.h>

static uint64_t tunnel_memory_footprint(void) {
	task_vm_info_data_t info;
	mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
	kern_return_t status = task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count);
	return status == KERN_SUCCESS && count >= TASK_VM_INFO_REV1_COUNT ? info.phys_footprint : 0;
}
*/
import "C"

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"runtime/metrics"
	"sync"
	"sync/atomic"
	"time"

	"github.com/metacubex/mihomo/adapter/provider"
	"github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/tunnel/statistic"
)

const (
	tunnelMemoryNormalInterval = 10 * time.Second
	tunnelMemoryBusyInterval   = time.Second
	tunnelMemoryFollowInterval = 2 * time.Second
	tunnelMemoryFollowDuration = 2 * time.Minute
	tunnelMemoryLowHeadroom    = 4 << 20
	tunnelMemoryLogSizeLimit   = 256 << 10
)

var activeTunnelMemory atomic.Pointer[tunnelMemoryProbe]

func init() {
	observeDelayMemory = startManualMemoryProbe
	provider.HealthCheckRoundHook = startHealthMemoryProbe
}

type tunnelMemoryProbe struct {
	mu           sync.Mutex
	logPath      string
	logFailed    bool
	startedAt    time.Time
	timer        *time.Timer
	nextSample   time.Time
	followUntil  time.Time
	manualActive int
	manualBatch  bool
	healthRounds int
	nextRoundID  uint64
}

func StartTunnelMemoryDiagnostics(homeDir string) {
	defer recoverExport("startTunnelMemoryDiagnostics")
	startIOSMemoryPolicy()
	if homeDir == "" {
		return
	}
	p := &tunnelMemoryProbe{
		logPath:   filepath.Join(homeDir, "tunnel_memory.log"),
		startedAt: time.Now(),
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if previous := activeTunnelMemory.Swap(p); previous != nil {
		previous.stop("tunnel_replaced")
	}
	interval := p.sample("tunnel_start")
	p.nextSample = time.Now().Add(interval)
	p.timer = time.AfterFunc(interval, p.tick)
}

func StopTunnelMemoryDiagnostics(event string) {
	defer recoverExport("stopTunnelMemoryDiagnostics")
	stopIOSMemoryPolicy()
	if p := activeTunnelMemory.Swap(nil); p != nil {
		p.stop(event)
	}
}

func RecordTunnelMemoryEvent(event string) {
	defer recoverExport("recordTunnelMemoryEvent")
	if event == "memory_pressure" {
		go releaseIOSMemory()
	}
	p := activeTunnelMemory.Load()
	if p == nil {
		return
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.timer != nil {
		p.follow()
		p.accelerate(p.sample(event))
	}
}

func (p *tunnelMemoryProbe) stop(event string) {
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.timer != nil {
		p.timer.Stop()
		p.timer = nil
	}
	p.sample(event)
}

func startManualMemoryProbe() func() {
	p := activeTunnelMemory.Load()
	if p == nil {
		return nil
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.timer == nil {
		return nil
	}
	p.manualActive++
	if !p.manualBatch {
		p.manualBatch = true
		p.accelerate(p.sample("manual_start"))
	}
	return func() {
		p.mu.Lock()
		p.manualActive--
		p.mu.Unlock()
	}
}

func startHealthMemoryProbe(targets int) func() {
	p := activeTunnelMemory.Load()
	if p == nil {
		return nil
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.timer == nil {
		return nil
	}
	p.nextRoundID++
	round := p.nextRoundID
	p.healthRounds++
	p.recordHealthRound("health_start", round, targets)
	p.accelerate(tunnelMemoryBusyInterval)
	return func() {
		p.mu.Lock()
		defer p.mu.Unlock()
		p.healthRounds--
		if p.timer != nil {
			p.follow()
			p.recordHealthRound("health_end", round, targets)
			p.accelerate(tunnelMemoryBusyInterval)
		}
	}
}

func (p *tunnelMemoryProbe) follow() {
	p.followUntil = time.Now().Add(tunnelMemoryFollowDuration)
}

func (p *tunnelMemoryProbe) accelerate(interval time.Duration) {
	if time.Until(p.nextSample) > interval {
		p.nextSample = time.Now().Add(interval)
		p.timer.Reset(interval)
	}
}

func (p *tunnelMemoryProbe) tick() {
	defer recoverExport("tunnelMemorySample")
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.timer == nil || time.Now().Before(p.nextSample) {
		return
	}
	event := "sample"
	if p.manualBatch && p.manualActive == 0 {
		event = "manual_end"
		p.manualBatch = false
		p.follow()
	}
	interval := p.sample(event)
	p.nextSample = time.Now().Add(interval)
	p.timer.Reset(interval)
}

func (p *tunnelMemoryProbe) sample(event string) time.Duration {
	samples := [...]metrics.Sample{
		{Name: "/memory/classes/total:bytes"},
		{Name: "/memory/classes/heap/released:bytes"},
		{Name: "/memory/classes/heap/free:bytes"},
		{Name: "/memory/classes/heap/unused:bytes"},
		{Name: "/memory/classes/heap/stacks:bytes"},
		{Name: "/gc/heap/live:bytes"},
		{Name: "/gc/cycles/total:gc-cycles"},
		{Name: "/cpu/classes/gc/total:cpu-seconds"},
	}
	metrics.Read(samples[:])
	footprint := tunnelFootprint()
	headroom := tunnelAvailableMemory()
	tcp, udp := 0, 0
	statistic.DefaultManager.Range(func(tracker statistic.Tracker) bool {
		metadata := tracker.Info().Metadata
		if metadata == nil {
			return true
		}
		switch metadata.NetWork {
		case constant.TCP:
			tcp++
		case constant.UDP:
			udp++
		}
		return true
	})

	p.record(event,
		"footprint_bytes=%d headroom_bytes=%d go_bytes=%d live_heap_bytes=%d heap_free_bytes=%d heap_unused_bytes=%d stack_bytes=%d gc_cycles=%d gc_cpu_ms=%.2f goroutines=%d tcp=%d udp=%d manual_active=%d health_rounds=%d health_active=%d health_peak=%d",
		footprint, headroom, samples[0].Value.Uint64()-samples[1].Value.Uint64(),
		samples[5].Value.Uint64(), samples[2].Value.Uint64(), samples[3].Value.Uint64(),
		samples[4].Value.Uint64(), samples[6].Value.Uint64(), samples[7].Value.Float64()*1000,
		runtime.NumGoroutine(), tcp, udp, p.manualActive, p.healthRounds,
		iosHealthProbeGate.active.Load(), iosHealthProbeGate.peak.Load(),
	)
	switch {
	case p.manualActive != 0 || p.healthRounds != 0 || (footprint != 0 && headroom < tunnelMemoryLowHeadroom):
		return tunnelMemoryBusyInterval
	case time.Now().Before(p.followUntil):
		return tunnelMemoryFollowInterval
	default:
		return tunnelMemoryNormalInterval
	}
}

func tunnelFootprint() uint64 { return uint64(C.tunnel_memory_footprint()) }

func tunnelAvailableMemory() uint64 {
	return uint64(C.os_proc_available_memory())
}

func recordHealthProbeGate(event string, headroom uint64) {
	p := activeTunnelMemory.Load()
	if p == nil {
		return
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.timer != nil {
		p.record(event, "headroom_bytes=%d health_active=%d health_peak=%d",
			headroom, iosHealthProbeGate.active.Load(), iosHealthProbeGate.peak.Load())
	}
}

func recordHealthCheckReload(cancelled int) {
	p := activeTunnelMemory.Load()
	if p == nil {
		return
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.timer != nil {
		p.record("health_reload_cancel", "providers=%d health_active=%d",
			cancelled, iosHealthProbeGate.active.Load())
	}
}

func (p *tunnelMemoryProbe) recordHealthRound(event string, round uint64, targets int) {
	p.record(event, "round=%d targets=%d health_rounds=%d", round, targets, p.healthRounds)
}

func (p *tunnelMemoryProbe) record(event, format string, fields ...any) {
	record := fmt.Sprintf("%s [TunnelMemory] event=%s pid=%d elapsed_ms=%d ",
		time.Now().UTC().Format(time.RFC3339Nano), event, os.Getpid(), time.Since(p.startedAt).Milliseconds())
	record += fmt.Sprintf(format, fields...) + "\n"
	if err := appendTunnelMemoryRecord(p.logPath, record); err != nil && !p.logFailed {
		p.logFailed = true
		fmt.Fprintf(os.Stderr, "[TunnelMemory] failed to save sample: %v\n", err)
	}
}

func appendTunnelMemoryRecord(path, record string) error {
	if info, err := os.Stat(path); err == nil && info.Size()+int64(len(record)) > tunnelMemoryLogSizeLimit {
		if err := os.Rename(path, path+".previous"); err != nil {
			return err
		}
	}
	file, err := os.OpenFile(path, os.O_CREATE|os.O_WRONLY|os.O_APPEND, 0o600)
	if err != nil {
		return err
	}
	_, writeErr := file.WriteString(record)
	return errors.Join(writeErr, file.Close())
}
