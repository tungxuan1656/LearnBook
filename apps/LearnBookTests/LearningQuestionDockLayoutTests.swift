#if canImport(UIKit)
@testable import LearnBook
import SwiftUI
import UIKit
import XCTest

@MainActor
final class LearningQuestionDockLayoutTests: XCTestCase {
    private struct DockLayoutMeasurement {
        var panelHeight: CGFloat = 0
        var transcriptFrame: CGRect = .zero
        var dockFrame: CGRect = .zero
    }

    private struct DockHostView: View {
        let question: LearningState.Question
        let transcriptContentHeight: CGFloat
        let onMeasure: (DockLayoutMeasurement) -> Void

        @State private var draft = LearningAnswerDraft()
        @State private var measurement = DockLayoutMeasurement()

        var body: some View {
            GeometryReader { geometry in
                VStack(spacing: 0) {
                    Color.clear.frame(height: 56)
                        .layoutPriority(2)
                    VStack(spacing: 0) {
                        ScrollView {
                            Color.clear.frame(height: transcriptContentHeight)
                        }
                        .frame(minHeight: 0)
                        .onGeometryChange(for: CGRect.self) {
                            $0.frame(in: .named("dockTestPanel"))
                        } action: { frame in
                            measurement.panelHeight = geometry.size.height
                            measurement.transcriptFrame = frame
                            onMeasure(measurement)
                        }

                        LearningQuestionDock(
                            question: question,
                            draft: $draft,
                            canSubmit: true,
                            maxHeight: geometry.size.height * 0.8
                        ) { _ in }
                            .id(question.id)
                            .onGeometryChange(for: CGRect.self) {
                                $0.frame(in: .named("dockTestPanel"))
                            } action: { frame in
                                measurement.panelHeight = geometry.size.height
                                measurement.dockFrame = frame
                                onMeasure(measurement)
                            }
                            .layoutPriority(1)
                    }
                }
                .coordinateSpace(name: "dockTestPanel")
            }
        }
    }

    func testShortKnowledgeCheckSizesToContentWithoutExcessBlankSpace() async throws {
        let optionA = "It takes a watch out of its waistcoat pocket."
        let optionB = "It runs close by while she is sitting on the bank."
        let optionC = "It stops to pick daisies."
        let question = LearningState.Question(
            id: "alice-short",
            stage: .probe,
            prompt: "Which detail makes Alice decide to follow the White Rabbit?",
            options: [optionA, optionB, optionC],
            answer: nil,
            correctOption: nil,
            explanation: nil
        )
        let panelSize = CGSize(width: 402, height: 812)
        let measured = try await measure(question: question, in: panelSize, transcriptContentHeight: 100)
        let maxHeight = measured.panelHeight * 0.8

        XCTAssertGreaterThan(measured.dockFrame.height, 250)
        XCTAssertLessThan(
            measured.dockFrame.height,
            maxHeight - 100,
            "Short Knowledge Check should shrink-wrap its content instead of expanding to maxHeight (\(measured.dockFrame.height) vs \(maxHeight))"
        )
        XCTAssertLessThanOrEqual(measured.dockFrame.width, panelSize.width + 0.5)
        XCTAssertGreaterThan(
            measured.transcriptFrame.height,
            250,
            "Transcript above a short Knowledge Check should keep generous visible height (\(measured.transcriptFrame.height))"
        )
    }

    func testTallMultipleChoiceRespectsMaxHeightCap() async throws {
        let options = (1 ... 12).map { index in
            "Option \(index): A detailed explanation describing why Alice reacts with curiosity and follows the White Rabbit."
        }
        let question = LearningState.Question(
            id: "alice-tall",
            stage: .probe,
            prompt: "Which sequence of details best explains why Alice decides to jump down the rabbit-hole?",
            options: options,
            answer: nil,
            correctOption: nil,
            explanation: nil
        )
        let panelSize = CGSize(width: 402, height: 778)
        let measured = try await measure(question: question, in: panelSize)
        let maxHeight = measured.panelHeight * 0.8

        XCTAssertLessThanOrEqual(
            measured.dockFrame.height,
            maxHeight + 10,
            "Tall MCQ dock must stay within the 80% height cap plus outer bottom padding (\(measured.dockFrame.height) vs \(maxHeight))"
        )
        XCTAssertLessThanOrEqual(measured.dockFrame.width, panelSize.width + 0.5)
        XCTAssertGreaterThan(
            measured.dockFrame.height,
            maxHeight - 40,
            "Tall MCQ dock should use available space up to the cap (\(measured.dockFrame.height) vs \(maxHeight))"
        )
        XCTAssertGreaterThanOrEqual(
            measured.transcriptFrame.height,
            measured.panelHeight - 56 - maxHeight - 20
        )
    }

    func testLongPromptAndAccessibilityTypeStayWithinCap() async throws {
        let sentence = "Consider how Lewis Carroll contrasts Alice's sleepy boredom on the riverbank "
            + "with a talking White Rabbit checking a waistcoat pocket watch."
        let longPrompt = Array(repeating: sentence, count: 6).joined(separator: " ")
        let optionA = "The talking rabbit with a pocket watch breaks her boredom."
        let optionB = "She wants to hear her sister finish reading the book."
        let optionC = "She is looking for a shaded place to nap."
        let optionD = "She wants to follow a trail of marmalade jars."
        let question = LearningState.Question(
            id: "alice-long-prompt-ax",
            stage: .probe,
            prompt: longPrompt,
            options: [optionA, optionB, optionC, optionD],
            answer: nil,
            correctOption: nil,
            explanation: nil
        )
        let panelSize = CGSize(width: 402, height: 778)
        for dynamicType in [DynamicTypeSize.accessibility3, .accessibility5] {
            let measured = try await measure(
                question: question,
                in: panelSize,
                dynamicTypeSize: dynamicType
            )
            let maxHeight = measured.panelHeight * 0.8

            XCTAssertLessThanOrEqual(
                measured.dockFrame.height,
                maxHeight + 10,
                "Long prompt + \(dynamicType) dock must stay within cap (\(measured.dockFrame.height) vs \(maxHeight))"
            )
            XCTAssertLessThanOrEqual(
                measured.dockFrame.width,
                panelSize.width + 0.5,
                "Long prompt + \(dynamicType) dock must not overflow width (\(measured.dockFrame.width) vs \(panelSize.width))"
            )
            XCTAssertGreaterThan(measured.dockFrame.height, 300)
        }
    }

    func testCollapsedCheckRemainsCompact() async throws {
        let question = LearningState.Question(
            id: "alice-collapsed",
            stage: .check,
            prompt: "Which detail makes Alice decide to follow the White Rabbit?",
            options: ["Pocket watch", "Pink eyes", "Daisies"],
            answer: nil,
            correctOption: nil,
            explanation: nil
        )
        let panelSize = CGSize(width: 402, height: 778)
        let measured = try await measure(question: question, in: panelSize)

        XCTAssertLessThan(
            measured.dockFrame.height,
            100,
            "Collapsed check dock should stay compact (\(measured.dockFrame.height))"
        )
        XCTAssertGreaterThan(measured.transcriptFrame.height, panelSize.height - 120)
    }

    func testRecallQuestionSizesToContentAndCapsAtAccessibilitySizes() async throws {
        let question = LearningState.Question(
            id: "alice-recall",
            stage: .probe,
            prompt: "In your own words, what catches Alice's attention about the White Rabbit?",
            options: [],
            answer: nil,
            correctOption: nil,
            explanation: nil,
            recall: true
        )
        let panelSize = CGSize(width: 402, height: 778)

        let standard = try await measure(question: question, in: panelSize)
        let maxHeight = standard.panelHeight * 0.8
        XCTAssertLessThan(
            standard.dockFrame.height,
            maxHeight - 100,
            "Short recall dock should size to content (\(standard.dockFrame.height) vs \(maxHeight))"
        )
        XCTAssertLessThanOrEqual(standard.dockFrame.width, panelSize.width + 0.5)

        let accessible = try await measure(question: question, in: panelSize, dynamicTypeSize: .accessibility5)
        XCTAssertLessThanOrEqual(
            accessible.dockFrame.height,
            maxHeight + 10,
            "AX5 recall dock must stay within cap (\(accessible.dockFrame.height) vs \(maxHeight))"
        )
        XCTAssertLessThanOrEqual(accessible.dockFrame.width, panelSize.width + 0.5)
    }

    private func measure(
        question: LearningState.Question,
        in size: CGSize,
        transcriptContentHeight: CGFloat = 1200,
        dynamicTypeSize: DynamicTypeSize = .large
    ) async throws -> DockLayoutMeasurement {
        var latest = DockLayoutMeasurement()
        let rootView = DockHostView(
            question: question,
            transcriptContentHeight: transcriptContentHeight
        ) { latest = $0 }
            .environment(\.dynamicTypeSize, dynamicTypeSize)
            .ignoresSafeArea()
        let controller = UIHostingController(rootView: rootView)
        let windowScene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene
        )
        let window = UIWindow(windowScene: windowScene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.frame = window.bounds
        controller.view.setNeedsLayout()
        controller.view.layoutIfNeeded()

        for _ in 0 ..< 10 {
            try? await Task.sleep(for: .milliseconds(50))
            controller.view.layoutIfNeeded()
            if latest.dockFrame.height > 0 {
                break
            }
        }
        try? await Task.sleep(for: .milliseconds(100))
        controller.view.layoutIfNeeded()
        window.isHidden = true
        return latest
    }
}
#endif
