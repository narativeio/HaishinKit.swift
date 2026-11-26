import AVFoundation
import CoreMedia
import Foundation
import XCTest
@testable import HaishinKit
@testable import SRTHaishinKit

/// Regression: SRTStream stayed in .publish and dropped every TS packet (0 bytes sent while connected).
final class SRTStreamPipelineTests: XCTestCase {
    private func makeFrame(_ i: Int) -> CMSampleBuffer {
        var pb: CVPixelBuffer?
        CVPixelBufferCreate(nil, 640, 360, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &pb)
        CVPixelBufferLockBaseAddress(pb!, [])
        memset(CVPixelBufferGetBaseAddress(pb!), Int32(i % 255), CVPixelBufferGetDataSize(pb!))
        CVPixelBufferUnlockBaseAddress(pb!, [])
        var fd: CMVideoFormatDescription?
        CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: pb!, formatDescriptionOut: &fd)
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 30), presentationTimeStamp: CMTime(value: CMTimeValue(i), timescale: 30), decodeTimeStamp: .invalid)
        var sb: CMSampleBuffer?
        CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: pb!, formatDescription: fd!, sampleTiming: &timing, sampleBufferOut: &sb)
        return sb!
    }

    func testVideoReachesListener() {
        let listener = SRTConnection()
        listener.open(URL(string: "srt://0.0.0.0:19400?latency=120"), mode: .listener)
        let caller = SRTConnection()
        let stream = SRTStream(caller)
        stream.attachRawMedia(.video)
        stream.videoSettings.videoSize = CGSize(width: 640, height: 360)
        caller.open(URL(string: "srt://127.0.0.1:19400?latency=120"))
        XCTAssertTrue(caller.connected)
        stream.publish("")
        for i in 0..<90 {
            stream.appendSampleBuffer(makeFrame(i))
            RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 30))
        }
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        _ = caller.socket?.bstats()
        let sent = caller.socket?.perf.byteSentTotal ?? 0
        let client = listener.clients.first
        _ = client?.bstats()
        XCTAssertGreaterThan(sent, 10_000)
        XCTAssertGreaterThan(client?.perf.byteRecvTotal ?? 0, 10_000)
        caller.close(); listener.close()
    }
}
