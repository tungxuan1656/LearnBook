@testable import LearnBook
import XCTest

@MainActor
final class KnowledgeIntakeTests: XCTestCase {
    func testSourceLabelsDistinguishSessionsButNotRecordsFromTheSameSession() {
        let first = record(sessionId: 41, entryId: 1)
        let sameSession = record(sessionId: 41, entryId: 2)
        let otherSession = record(sessionId: 98, entryId: 1)
        let records = [otherSession, first, sameSession]
        let title = "Practice"
        let firstLabel = KnowledgeIntakeView.sourceLabel(title, for: first, among: records)
        XCTAssertEqual(firstLabel, KnowledgeIntakeView.sourceLabel(title, for: sameSession, among: records))
        XCTAssertEqual(firstLabel, KnowledgeIntakeView.sourceLabel(title, for: first, among: Array(records.reversed())))
        XCTAssertNotEqual(firstLabel, KnowledgeIntakeView.sourceLabel(title, for: otherSession, among: records))
        XCTAssertEqual(title, KnowledgeIntakeView.sourceLabel(title, for: first, among: [first, sameSession]))
    }

    private func record(sessionId: Int, entryId: Int) -> KnowledgeRecord {
        KnowledgeRecord(
            id: "\(sessionId):\(entryId)", origin: .init(sessionId: sessionId, entryId: entryId),
            label: "Concept", summary: "Summary", link: nil, unavailable: nil, sources: nil,
            sourceTitle: "Practice", sourceCreatedAt: 1_700_000_000_000
        )
    }
}
