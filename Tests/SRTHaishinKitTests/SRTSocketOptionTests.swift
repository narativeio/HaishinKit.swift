import Foundation
import XCTest
import libsrt

@testable import SRTHaishinKit

final class SRTSocketOptionTests: XCTestCase {
    func testBeNarativeStreamIdIsKeptAsIs() {
        // Stream id sent percent-encoded (what the app should do)…
        let encoded = URL(string: "srt://example.com:9000?streamid=%23!::cs=external,u=abc&passphrase=secret12345&latency=200")!
        var options = SRTSocketOption.from(uri: encoded)
        XCTAssertEqual(options[.streamid] as? String, "#!::cs=external,u=abc")
        XCTAssertEqual(options[.passphrase] as? String, "secret12345")
        XCTAssertEqual(options[.latency] as? String, "200")

        // …or pasted raw, with a literal "#".
        let raw = URL(string: "srt://example.com:9000?streamid=#!::cs=external,u=abc&latency=200")!
        options = SRTSocketOption.from(uri: raw)
        XCTAssertEqual(options[.streamid] as? String, "#!::cs=external,u=abc")
        XCTAssertEqual(options[.latency] as? String, "200")
    }

    func testMalformedQueryDoesNotCrash() {
        let url = URL(string: "srt://example.com:9000?mode&latency=120&&=x&Latency2")!
        let options = SRTSocketOption.from(uri: url)
        XCTAssertEqual(options.count, 1)
        XCTAssertEqual(options[.latency] as? String, "120")
        XCTAssertTrue(SRTSocketOption.from(uri: URL(string: "srt://example.com:9000")!).isEmpty)
    }

    func testKeysAreCaseInsensitive() {
        let options = SRTSocketOption.from(uri: URL(string: "srt://h:1?StreamID=live&LATENCY=80")!)
        XCTAssertEqual(options[.streamid] as? String, "live")
        XCTAssertEqual(options[.latency] as? String, "80")
    }

    func testLatencyFromUrlIsNotZero() {
        let data = SRTSocketOption.latency.data("200")
        XCTAssertEqual(data?.withUnsafeBytes { $0.load(as: Int32.self) }, 200)
        XCTAssertEqual(SRTSocketOption.latency.data(500)?.withUnsafeBytes { $0.load(as: Int32.self) }, 500)
        XCTAssertNil(SRTSocketOption.latency.data("abc"), "an invalid value must be refused, not sent as 0")
    }

    func testOtherTypes() {
        XCTAssertEqual(SRTSocketOption.maxbw.data("1000000")?.withUnsafeBytes { $0.load(as: Int64.self) }, 1_000_000)
        XCTAssertEqual(SRTSocketOption.tlpktdrop.data("false")?.withUnsafeBytes { $0.load(as: Int32.self) }, 0)
        XCTAssertEqual(SRTSocketOption.tlpktdrop.data("1")?.withUnsafeBytes { $0.load(as: Int32.self) }, 1)
        XCTAssertEqual(SRTSocketOption.transtype.data("live")?.count, MemoryLayout<SRT_TRANSTYPE>.size)
    }
}
