import Foundation
@testable import LearnBook

enum FixtureTimeout: Error { case notReached }

actor ControlledSpeech {
    private(set) var calls: [String] = []
    private var pending: [Int: CheckedContinuation<Data, any Error>] = [:]

    func synthesize(_ text: String) async throws -> Data {
        let index = calls.count
        calls.append(text)
        return try await withCheckedThrowingContinuation { pending[index] = $0 }
    }

    func complete(_ index: Int, failingWith error: VieNeuError? = nil, bytes: Int = 1) {
        let request = pending.removeValue(forKey: index)
        if let error {
            request?.resume(throwing: error)
        } else {
            request?.resume(returning: Data(repeating: 1, count: bytes))
        }
    }

    func waitForCalls(_ count: Int) async throws {
        for _ in 0 ..< 200 {
            if calls.count >= count {
                return
            }
            try await Task.sleep(for: .milliseconds(5))
        }
        throw FixtureTimeout.notReached
    }
}

@MainActor
final class PlaybackFixture {
    final class Clip: ReadAloudAudio {
        let completion: @MainActor @Sendable (Bool) -> Void
        var rate: Float = 1
        private(set) var starts = 0
        private(set) var paused = false
        private(set) var stopped = false

        init(completion: @escaping @MainActor @Sendable (Bool) -> Void) {
            self.completion = completion
        }

        func play() -> Bool {
            starts += 1; return true
        }

        func pause() {
            paused = true
        }

        func stop() {
            stopped = true
        }

        func finish(success: Bool = true) {
            completion(success)
        }
    }

    let speech = ControlledSpeech()

    var synthesis: ReadAloudPlayback.Synthesis {
        let speech = speech
        return { try await speech.synthesize($0) }
    }

    private(set) var clips: [Clip] = []
    private(set) var deactivations = 0

    private(set) var durationReads = 0

    func player(
        rows: [String],
        clipDuration: TimeInterval = 60,
        initialIndex: Int = 0,
        onClipStarted: ((ReadAloudPlayback.Chapter, Int) -> Void)? = nil,
        nextChapter: ReadAloudPlayback.NextChapter? = nil
    ) -> ReadAloudPlayback {
        ReadAloudPlayback(
            chapter: .init(index: 0, title: "First", rows: rows),
            nextChapter: nextChapter,
            initialIndex: initialIndex,
            onClipStarted: onClipStarted,
            makeAudio: { [weak self] _, completion in
                let clip = Clip(completion: completion)
                self?.clips.append(clip)
                return clip
            },
            deactivateAudio: { [weak self] in self?.deactivations += 1 },
            durationOf: { [weak self] _ in
                self?.durationReads += 1
                return clipDuration
            }
        )
    }
}
