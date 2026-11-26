import Foundation
import XCTest

@testable import SRTHaishinKit

final class SRTConnectionErrorTests: XCTestCase {
    func testInvalidAddressIsReported() {
        let connection = SRTConnection()
        connection.open(URL(string: "rtmp://example.com/live"))
        XCTAssertNotNil(connection.lastError)
        XCTAssertFalse(connection.connected)
    }

    func testTooShortPassphraseIsReported() {
        let connection = SRTConnection()
        connection.open(URL(string: "srt://127.0.0.1:9?passphrase=short"))
        let message = connection.lastError ?? ""
        XCTAssertTrue(message.contains("passphrase"), message)
        XCTAssertFalse(connection.connected)
    }

    func testUnreachableServerIsReported() {
        let connection = SRTConnection()
        // Nothing listens on this port: the connection must fail with libsrt's reason, not silently.
        connection.open(URL(string: "srt://127.0.0.1:9?conntimeo=800&latency=200"))
        let message = connection.lastError ?? ""
        XCTAssertFalse(message.isEmpty)
        XCTAssertFalse(connection.connected)
        print("SRT error text:", message)
    }
}
