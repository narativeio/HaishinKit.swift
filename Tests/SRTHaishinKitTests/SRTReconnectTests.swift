import Foundation
import XCTest
@testable import SRTHaishinKit

/// Fermer puis rouvrir la même SRTConnection : l'ancienne socket ne doit plus annoncer « déconnecté »
/// après que la nouvelle s'est connectée.
final class SRTReconnectTests: XCTestCase {
    final class Watcher: NSObject {
        var falsesAfterReconnect = 0
        var armed = false
        var observation: NSKeyValueObservation?
    }

    func testReconnectIsNotFlaggedDisconnectedByOldSocket() throws {
        let listener = SRTConnection()
        listener.open(URL(string: "srt://0.0.0.0:19011"), mode: .listener)
        let caller = SRTConnection()
        let url = URL(string: "srt://127.0.0.1:19011")!
        caller.open(url, mode: .caller)
        XCTAssertTrue(caller.connected, caller.lastError ?? "")

        let watcher = Watcher()
        watcher.observation = caller.observe(\.connected, options: [.new]) { connection, _ in
            if watcher.armed && !connection.connected { watcher.falsesAfterReconnect += 1 }
        }
        for _ in 0..<10 {
            watcher.armed = false
            caller.close()
            caller.open(url, mode: .caller)
            XCTAssertTrue(caller.connected, caller.lastError ?? "")
            watcher.armed = true
            Thread.sleep(forTimeInterval: 0.3)
        }
        XCTAssertTrue(caller.connected, "connection should still be up")
        XCTAssertEqual(watcher.falsesAfterReconnect, 0, "stale 'disconnected' events from the old socket")
        caller.close()
        listener.close()
    }
}
