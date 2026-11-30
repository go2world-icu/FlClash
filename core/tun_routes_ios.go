//go:build ios

package core

import (
	"encoding/json"
	"net/netip"

	"github.com/metacubex/mihomo/constant"
	"go4.org/netipx"
)

type iosTunnelRoutes struct {
	Included []netip.Prefix `json:"included"`
	Excluded []netip.Prefix `json:"excluded"`
}

func IOSTunnelRoutes(options, local4, local6 string) string {
	var input struct {
		Included []string `json:"included"`
		Excluded []string `json:"excluded"`
	}
	if err := json.Unmarshal([]byte(options), &input); err != nil {
		return ""
	}
	requested := parseIOSTunPrefixes(input.Included)
	protected := parseIOSTunPrefixes([]string{local4, local6})
	configMu.Lock()
	defer configMu.Unlock()
	var routes iosTunnelRoutes
	if currentConfig != nil && currentConfig.General != nil {
		tun := currentConfig.General.Tun
		routes.Included = append(routes.Included, tun.RouteAddress...)
		routes.Included = append(routes.Included, tun.Inet4RouteAddress...)
		routes.Included = append(routes.Included, tun.Inet6RouteAddress...)
		routes.Excluded = append(routes.Excluded, tun.RouteExcludeAddress...)
		routes.Excluded = append(routes.Excluded, tun.Inet4RouteExcludeAddress...)
		routes.Excluded = append(routes.Excluded, tun.Inet6RouteExcludeAddress...)
	}
	if currentConfig != nil && currentConfig.DNS != nil {
		dns := currentConfig.DNS
		if dns.Enable && dns.EnhancedMode == constant.DNSFakeIP {
			for _, prefix := range []netip.Prefix{dns.FakeIPRange, dns.FakeIPRange6} {
				if prefix.IsValid() {
					protected = append(protected, prefix.Masked())
				}
			}
		}
	}
	has4, has6 := false, false
	for _, route := range requested {
		has4 = has4 || route.Addr().Is4()
		has6 = has6 || route.Addr().Is6()
	}
	var included, excluded netipx.IPSetBuilder
	for _, route := range routes.Included {
		if (route.Addr().Is4() && !has4) || (route.Addr().Is6() && !has6) {
			included.AddPrefix(route.Masked())
		}
	}
	for _, route := range requested {
		included.AddPrefix(route)
	}
	for _, route := range append(routes.Excluded, parseIOSTunPrefixes(input.Excluded)...) {
		excluded.AddPrefix(route.Masked())
	}
	for _, prefix := range protected {
		excluded.RemovePrefix(prefix)
	}
	includedSet, err := included.IPSet()
	if err != nil {
		return ""
	}
	// Only a family with explicit routes needs synthetic destinations added.
	for _, route := range includedSet.Prefixes() {
		has4 = has4 || route.Addr().Is4()
		has6 = has6 || route.Addr().Is6()
	}
	for _, prefix := range protected {
		if (prefix.Addr().Is4() && has4) || (prefix.Addr().Is6() && has6) {
			included.AddPrefix(prefix)
		}
	}
	includedSet, err = included.IPSet()
	if err != nil {
		return ""
	}
	excludedSet, err := excluded.IPSet()
	if err != nil {
		return ""
	}
	data, err := json.Marshal(iosTunnelRoutes{
		Included: includedSet.Prefixes(),
		Excluded: excludedSet.Prefixes(),
	})
	if err != nil {
		return ""
	}
	return string(data)
}

func parseIOSTunPrefixes(values []string) []netip.Prefix {
	var prefixes []netip.Prefix
	for _, value := range values {
		if prefix, err := netip.ParsePrefix(value); err == nil {
			prefixes = append(prefixes, prefix.Masked())
		}
	}
	return prefixes
}
