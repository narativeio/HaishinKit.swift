import AVFoundation
import Foundation
import XCTest
@testable import HaishinKit

/// Regression: after stopRunning()/startRunning() (reconnection, pause/resume), the audio codec had forgotten the
/// microphone format and never encoded audio again.
final class AudioCodecRestartTests: XCTestCase {
    private final class Counter: AudioCodecDelegate {
        var outputs = 0
        func audioCodec(_ codec: HaishinKit.AudioCodec, didOutput audioFormat: AVAudioFormat) {}
        func audioCodec(_ codec: HaishinKit.AudioCodec, didOutput audioBuffer: AVAudioBuffer, presentationTimeStamp: CMTime) { outputs += 1 }
        func audioCodec(_ codec: HaishinKit.AudioCodec, errorOccurred error: HaishinKit.AudioCodec.Error) {}
    }

    private func feed(_ codec: HaishinKit.AudioCodec, format: AVAudioFormat, count: Int, start: Int) {
        for i in 0..<count {
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1024)!
            buffer.frameLength = 1024
            let pts = CMTime(value: CMTimeValue((start + i) * 1024), timescale: CMTimeScale(format.sampleRate))
            codec.lockQueue.sync { codec.appendAudioBuffer(buffer, presentationTimeStamp: pts) }
        }
    }

    func testAudioIsEncodedAgainAfterRestart() {
        let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 48_000, channels: 1, interleaved: true)!
        let codec = HaishinKit.AudioCodec()
        let counter = Counter()
        codec.delegate = counter
        codec.lockQueue.sync { codec.inSourceFormat = format.streamDescription.pointee }
        codec.startRunning()
        feed(codec, format: format, count: 50, start: 0)
        codec.lockQueue.sync {}
        let first = counter.outputs
        XCTAssertGreaterThan(first, 0)

        codec.stopRunning()
        codec.startRunning()
        feed(codec, format: format, count: 50, start: 50)
        codec.lockQueue.sync {}
        XCTAssertGreaterThan(counter.outputs, first, "no audio encoded after restart")
    }
}
