import XCTest
@testable import PainelKit

final class ControlTests: XCTestCase {
    func testDeltaDirectionToneAndText() {
        let up = PainelDelta(change: 0.21, percent: 29.2, window: "59m", upIsGood: false)
        XCTAssertEqual(up.direction, .up)
        XCTAssertEqual(up.status, .warn)
        XCTAssertEqual(up.text(), "0,21 (29,2%) em 59m")
        let down = PainelDelta(from: 10, to: 8, window: "24h", digits: 1)
        XCTAssertEqual(down.direction, .down)
        XCTAssertEqual(down.status, .warn)
        XCTAssertEqual(down.text(), "2,0 (20,0%) em 24h")
        XCTAssertEqual(PainelDelta(change: 0, window: "").status, .unknown)
        XCTAssertNil(PainelDelta(from: 0, to: 5, window: "1h").percent)
    }

    func testRangeStats() {
        let t = Date(timeIntervalSince1970: 0)
        let r = PainelRange("1h", points: [PainelPoint(t, 3), PainelPoint(t.addingTimeInterval(60), 9), PainelPoint(t.addingTimeInterval(120), 5)])
        XCTAssertEqual(r.minimum, 3)
        XCTAssertEqual(r.maximum, 9)
        XCTAssertEqual(r.current, 5)
        XCTAssertNil(PainelRange("x", points: []).current)
    }

    func testChipCounts() {
        let c = PainelChip.counts([PainelChip("a"), PainelChip("b", status: .warn), PainelChip("c"), PainelChip("d", status: .crit)])
        XCTAssertEqual(c[.ok], 2)
        XCTAssertEqual(c[.warn], 1)
        XCTAssertEqual(c[.crit], 1)
    }

    func testLogFilterAndMatches() {
        let lines = [PainelLogLine(id: 0, source: "api", time: "1", level: .info, message: "GET /x 200"),
                     PainelLogLine(id: 1, source: "worker", time: "2", level: .error, message: "Timeout no gateway"),
                     PainelLogLine(id: 2, source: "worker", time: "3", level: .warn, message: "retry após timeout")]
        XCTAssertEqual(PainelLogLine.filter(lines, query: "timeout").map(\.id), [1, 2])
        XCTAssertEqual(PainelLogLine.filter(lines, query: "  ").count, 3)
        XCTAssertEqual(PainelLogLine.filter(lines, query: "apos").map(\.id), [2])
        XCTAssertEqual(PainelLogLine.filter(lines, query: "error").map(\.id), [1])
        let text = "timeout, TIMEOUT"
        XCTAssertEqual(PainelLogLine.matches(text, query: "timeout").count, 2)
        XCTAssertTrue(PainelLogLine.matches(text, query: "").isEmpty)
        XCTAssertEqual(PainelLogLine.Level.error.status, .crit)
    }

    func testUptimeRowStatus() {
        XCTAssertEqual(PainelUptimeRow.status(99.95, target: 99.9), .ok)
        XCTAssertEqual(PainelUptimeRow.status(99.4, target: 99.9), .warn)
        XCTAssertEqual(PainelUptimeRow.status(97.8, target: 99.9), .crit)
    }

    func testAChipGridLimitKeepsProblemsFirstAndCountsTheRest() {
        let chips = [PainelChip("a"), PainelChip("b", status: .crit), PainelChip("c"), PainelChip("d", status: .warn), PainelChip("e")]
        let (kept, rest) = PainelChipGrid.kept(chips, sort: true, limit: 3)
        XCTAssertEqual(kept.map(\.name), ["b", "d"])
        XCTAssertEqual(rest, 3)
        XCTAssertEqual(PainelChipGrid.kept(chips, sort: false, limit: nil).rest, 0)
        XCTAssertEqual(PainelChipGrid.kept(chips, sort: false, limit: 5).chips.count, 5)
    }

    func testALogLineIsReadForItsTimeSourceAndLevel() {
        let line = PainelLogLine.parse("2026-03-01T10:42:07Z [api] WARN slow answer from 203.0.113.4", id: 7)
        XCTAssertEqual(line.time, "10:42:07")
        XCTAssertEqual(line.source, "api")
        XCTAssertEqual(line.level, .warn)
        XCTAssertEqual(line.message, "2026-03-01T10:42:07Z [api] WARN slow answer from 203.0.113.4")
        let plain = PainelLogLine.parse("listening on port 8080", id: 1)
        XCTAssertEqual(plain.level, PainelLogLine.Level.none)
        XCTAssertEqual(plain.time, "")
        XCTAssertEqual(PainelLogLine.Level.named(in: "panic: out of memory"), .error)
    }

    func testStripWordsNameTicksThatAreNotDays() {
        let words = PainelStripWords(ago: { "\($0)h ago" }, span: "24h", incidents: { "\($0) bad hours" })
        XCTAssertEqual(words.ago(3), "3h ago")
        XCTAssertEqual(words.incidents(2), "2 bad hours")
        XCTAssertEqual(words.span, "24h")
    }
}
