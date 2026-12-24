import Testing
import Foundation
#if canImport(Speech) && !os(watchOS)
import Speech
import AVFoundation
@testable import MiraFeatures

/// Tapping the mic on a phone crashed the app (build 13): Speech and the audio engine call back
/// off the main thread, and a closure written inside the @MainActor listener traps there under
/// Swift 6. Each callback is now made outside the actor; these call them from a background queue
/// as the system does, and would stop the test run where the old closures stopped the app.
@Suite("The mic's callbacks run off the main thread")
struct SpeechCallbacksOffMainTests {
    private func offMain(_ work: @escaping @Sendable () -> Void) async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                #expect(!Thread.isMainThread)
                work()
                done.resume()
            }
        }
    }

    @Test func theSpeechAnswerReachesTheMainActor() async {
        let heard = await withCheckedContinuation { (got: CheckedContinuation<Bool, Never>) in
            let callback = SpeechListener.onAuthorization { status in
                MainActor.assertIsolated()
                got.resume(returning: status == .denied)
            }
            DispatchQueue.global().async { callback(.denied) }
        }
        #expect(heard)
    }

    @Test func theMicrophoneSoundIsFedFromTheAudioThread() async throws {
        let request = SFSpeechAudioBufferRecognitionRequest()
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1024))
        buffer.frameLength = 1024
        nonisolated(unsafe) let tap = SpeechListener.feeding(request)
        nonisolated(unsafe) let sound = buffer
        await offMain { tap(sound, AVAudioTime(hostTime: 0)) }
        request.endAudio()
    }

    @Test func whatWasHeardReachesTheMainActor() async {
        let done = await withCheckedContinuation { (got: CheckedContinuation<Bool, Never>) in
            let callback = SpeechListener.onHeard { said, done in
                MainActor.assertIsolated()
                got.resume(returning: said == nil && done)
            }
            DispatchQueue.global().async { callback(nil, CocoaError(.userCancelled)) }
        }
        #expect(done)
    }

    @Test func theListenerUsesTheOffActorCallbacks() throws {
        let here = URL(fileURLWithPath: #filePath)
        let file = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/MiraFeatures/Root/CaptureSheets.swift")
        let source = try String(contentsOf: file, encoding: .utf8)
        #expect(source.contains("SFSpeechRecognizer.requestAuthorization(Self.onAuthorization"))
        #expect(source.contains("block: Self.feeding(request))"))
        #expect(source.contains("resultHandler: Self.onHeard"))
        #expect(source.contains("nonisolated static func onAuthorization"))
        #expect(source.contains("nonisolated static func feeding"))
        #expect(source.contains("nonisolated static func onHeard"))
    }
}
#endif
