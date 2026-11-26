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

final class SRTLoopbackTests: XCTestCase {
    private func listener(port: Int, passphrase: String?) -> SRTConnection {
        let listener = SRTConnection()
        var url = "srt://0.0.0.0:\(port)?latency=200"
        if let passphrase { url += "&passphrase=\(passphrase)" }
        listener.open(URL(string: url), mode: .listener)
        XCTAssertNil(listener.lastError)
        return listener
    }

    func testCallerConnectsWithPassphraseAndStreamId() {
        let listener = listener(port: 19_001, passphrase: "secret-phrase-42")
        let caller = SRTConnection()
        caller.open(URL(string: "srt://127.0.0.1:19001?latency=200&streamid=%23!::cs=external,u=abc&passphrase=secret-phrase-42"))
        XCTAssertNil(caller.lastError, caller.lastError ?? "")
        XCTAssertTrue(caller.connected)
        caller.close()
        listener.close()
    }

    func testWrongPassphraseGivesReadableReason() {
        let listener = listener(port: 19_002, passphrase: "secret-phrase-42")
        let caller = SRTConnection()
        caller.open(URL(string: "srt://127.0.0.1:19002?latency=200&passphrase=wrong-phrase-99&conntimeo=1500"))
        XCTAssertFalse(caller.connected)
        let message = caller.lastError ?? ""
        XCTAssertFalse(message.isEmpty)
        print("SRT wrong passphrase:", message)
        listener.close()
    }
}

final class SRTStatsTests: XCTestCase {
    /// Regression: reading stats used to overflow `perf` and crash the socket loop (EXC_BAD_ACCESS at 0x50).
    func testReadingStatsWhileTheConnectionBreaksDoesNotCrash() {
        for round in 0..<5 {
            let port = 19_300 + round
            let listener = SRTConnection()
            listener.open(URL(string: "srt://0.0.0.0:\(port)?latency=120"), mode: .listener)
            let caller = SRTConnection()
            caller.open(URL(string: "srt://127.0.0.1:\(port)?latency=120&peeridletimeo=800"))
            XCTAssertTrue(caller.connected, "round \(round)")
            DispatchQueue.global().async {
                Thread.sleep(forTimeInterval: 0.3)
                listener.close()
            }
            let stop = Date().addingTimeInterval(1.5)
            while Date() < stop {
                _ = caller.performanceData
                RunLoop.current.run(until: Date().addingTimeInterval(0.01))
            }
            caller.close()
        }
    }
}
