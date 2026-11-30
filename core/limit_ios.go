//go:build ios

package core

import "runtime/debug"

const delayTestConcurrency = 8

func init() {
	debug.SetMemoryLimit(35 << 20)
	debug.SetGCPercent(10)
}
