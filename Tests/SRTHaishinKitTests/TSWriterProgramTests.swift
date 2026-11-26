import AVFoundation
import Foundation
import XCTest
@testable import HaishinKit

/// Regression: with audio and video expected, the TS writer must not announce the program (PMT) nor write any
/// packet before both are configured; it used to send an audio-only PMT first.
final class TSWriterProgramTests: XCTestCase {
    private final class Sink: TSWriterDelegate {
        var writes = 0
        func writer(_ writer: TSWriter, didRotateFileHandle timestamp: CMTime) {}
        func writer(_ writer: TSWriter, didOutput data: Data) { writes += 1 }
    }

    func testNothingIsWrittenUntilVideoIsConfiguredToo() {
        let writer = TSWriter()
        let sink = Sink()
        writer.delegate = sink
        writer.expectedMedias = [.audio, .video]
        let aac = AVAudioFormat(settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 48_000,
            AVNumberOfChannelsKey: 1,
        ])!
        writer.audioCodec(HaishinKit.AudioCodec(), didOutput: aac)
        XCTAssertEqual(sink.writes, 0, "an audio-only program was announced before the video was ready")
    }

    func testAudioOnlyStreamStillWrites() {
        let writer = TSWriter()
        let sink = Sink()
        writer.delegate = sink
        writer.expectedMedias = [.audio]
        let aac = AVAudioFormat(settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 48_000,
            AVNumberOfChannelsKey: 1,
        ])!
        writer.audioCodec(HaishinKit.AudioCodec(), didOutput: aac)
        XCTAssertGreaterThan(sink.writes, 0)
    }
}
