import Flutter
import UIKit
import XCTest

class RunnerTests: XCTestCase {
  private func decodeOptions(_ json: String) throws -> VpnOptions {
    try JSONDecoder().decode(VpnOptions.self, from: Data(json.utf8))
  }

  func testVpnOptionsDecodeRoutesAndTransportSettings() throws {
    let options = try decodeOptions(
      #"{"routes":["0.0.0.0/0","::/0"],"mtu":1400,"ipv6":true,"dnsHijacking":true,"allowBypass":false,"congestionController":"bbr"}"#
    )
    XCTAssertEqual(options.routeAddress, ["0.0.0.0/0", "::/0"])
    XCTAssertEqual(options.effectiveMTU, 1400)
    XCTAssertTrue(options.ipv6)
    XCTAssertTrue(options.dnsHijacking)
    XCTAssertFalse(options.allowBypass)
    XCTAssertEqual(options.congestionController, "bbr")
  }

  func testVpnOptionsKeepTunnelResolverReachableWithExplicitEmptyRoutes() throws {
    let empty = try decodeOptions(#"{"routes":[]}"#)
    let missing = try decodeOptions(#"{"mtu":1500}"#)
    XCTAssertEqual(empty.routeAddress, [])
    XCTAssertNil(missing.routeAddress)
    XCTAssertEqual(missing.effectiveMTU, 1500)
    XCTAssertEqual(empty.resolvedRouteStrings(ipv6: false), [
      VpnTunnelNetwork.ipv4Route,
    ])
    XCTAssertEqual(empty.resolvedRouteStrings(ipv6: true), [
      VpnTunnelNetwork.ipv6Route,
    ])
    XCTAssertEqual(
      missing.resolvedRouteStrings(ipv6: false),
      ["0.0.0.0/0", VpnTunnelNetwork.ipv4Route]
    )
    XCTAssertEqual(
      missing.resolvedRouteStrings(ipv6: true),
      ["::/0", VpnTunnelNetwork.ipv6Route]
    )
  }

  func testVpnOptionRoutesFilterFamilyAndFallbackOnMalformed() throws {
    let mixed = try decodeOptions(
      #"{"routes":["10.0.0.0/8","fd00::/8","0.0.0.0/0"]}"#
    )
    XCTAssertEqual(
      mixed.resolvedRouteStrings(ipv6: false),
      ["10.0.0.0/8", "0.0.0.0/0", VpnTunnelNetwork.ipv4Route]
    )
    XCTAssertEqual(
      mixed.resolvedRouteStrings(ipv6: true),
      ["fd00::/8", VpnTunnelNetwork.ipv6Route]
    )

    let malformed = try decodeOptions(
      #"{"routes":["10.0.0.0/8","not-a-route"]}"#
    )
    XCTAssertEqual(
      malformed.resolvedRouteStrings(ipv6: false),
      ["0.0.0.0/0", VpnTunnelNetwork.ipv4Route]
    )
    XCTAssertEqual(
      malformed.resolvedRouteStrings(ipv6: true),
      ["::/0", VpnTunnelNetwork.ipv6Route]
    )
  }

  func testVpnOptionsAddTunnelResolverRouteAfterPrivateBypass() throws {
    let options = try decodeOptions(
      #"{"routes":["10.0.0.0/8","192.168.0.0/16"]}"#
    )
    XCTAssertEqual(
      options.resolvedRouteStrings(ipv6: false),
      ["10.0.0.0/8", "192.168.0.0/16", VpnTunnelNetwork.ipv4Route]
    )
  }

  func testVpnOptionsDoNotDuplicateTunnelResolverRoute() throws {
    let options = try decodeOptions(
      #"{"routes":["172.19.0.0/30","fdfe:dcba:9876::/126"]}"#
    )
    XCTAssertEqual(
      options.resolvedRouteStrings(ipv6: false),
      [VpnTunnelNetwork.ipv4Route]
    )
    XCTAssertEqual(
      options.resolvedRouteStrings(ipv6: true),
      [VpnTunnelNetwork.ipv6Route]
    )
  }

  func testVpnOptionsClampMtu() {
    var options = VpnOptions()
    options.mtu = 100
    XCTAssertEqual(options.effectiveMTU, 1280)
    options.mtu = 100_000
    XCTAssertEqual(options.effectiveMTU, 65535)
  }

  func testEventBufferLongPollWakesOnAppend() async {
    let buffer = EventBuffer()
    let poll = Task { await buffer.waitForEvents(after: 0, timeout: 2) }
    try? await Task.sleep(nanoseconds: 50_000_000)
    buffer.append("{\"tick\":1}")
    let result = await poll.value
    XCTAssertEqual(result.events, ["{\"tick\":1}"])
    XCTAssertEqual(result.seq, 1)

    let acknowledged = buffer.drain(after: 1)
    XCTAssertTrue(acknowledged.events.isEmpty)
    let usage = buffer.usage
    XCTAssertEqual(usage.batches, 0)
    XCTAssertEqual(usage.bytes, 0)
  }

  func testEventBufferLongPollTimesOutAndCancels() async {
    let buffer = EventBuffer()
    let timedOut = await buffer.waitForEvents(after: 0, timeout: 0.02)
    XCTAssertTrue(timedOut.events.isEmpty)

    let poll = Task { await buffer.waitForEvents(after: 0, timeout: 10) }
    try? await Task.sleep(nanoseconds: 20_000_000)
    poll.cancel()
    let cancelled = await poll.value
    XCTAssertTrue(cancelled.events.isEmpty)
  }
}
