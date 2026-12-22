import SwiftUI
import XCTest
@testable import PainelKit

final class FormatTests: XCTestCase {
    func testDurationsLatencyAndPercentages() {
        XCTAssertEqual(PainelFormat.hoursMinutes(seconds: 7 * 3600 + 5 * 60), "7h05")
        XCTAssertEqual(PainelFormat.hoursMinutes(seconds: 45 * 60), "45 min")
        XCTAssertEqual(PainelFormat.ms(240.4), "240 ms")
        XCTAssertEqual(PainelFormat.ms(1240), "1,2 s")
        XCTAssertEqual(PainelFormat.ms(nil), "—")
        XCTAssertEqual(PainelFormat.percent(12.4), "12%")
        XCTAssertEqual(PainelFormat.percent(4.1), "4,1%")
        XCTAssertEqual(PainelFormat.percent(99.98), "99,98%")
        XCTAssertEqual(PainelFormat.percent(100), "100%")
    }

    func testGroupedAgeAndClock() {
        XCTAssertEqual(PainelFormat.grouped(12480), "12.480")
        XCTAssertEqual(PainelFormat.age(20), "agora")
        XCTAssertEqual(PainelFormat.age(600), "10 min")
        XCTAssertEqual(PainelFormat.age(3 * 3600), "3 h")
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let d = cal.date(from: DateComponents(year: 2026, month: 1, day: 2, hour: 7, minute: 5))!
        XCTAssertEqual(PainelFormat.clock(d, calendar: cal), "07:05")
    }
}

final class StatusTests: XCTestCase {
    func testStatusOrderAndWorst() {
        XCTAssertLessThan(PainelStatus.ok, .warn)
        XCTAssertEqual(PainelStatus.worst([.ok, .crit, .warn]), .crit)
        XCTAssertEqual(PainelStatus.worst([]), .ok)
        XCTAssertTrue(PainelStatus.warn.isProblem)
        XCTAssertFalse(PainelStatus.info.isProblem)
    }

    func testSparkRowsWorstFirstPendingLastThenByName() {
        let rows = [PainelSparkRow(name: "b", status: .ok), PainelSparkRow(name: "z", status: .unknown),
                    PainelSparkRow(name: "a", status: .ok), PainelSparkRow(name: "c", status: .crit),
                    PainelSparkRow(name: "d", status: .warn)]
        XCTAssertEqual(PainelSparkRow.ordered(rows).map(\.name), ["c", "d", "a", "b", "z"])
    }

    func testSparkRowValuesTakeTheRowStatusUnlessToned() {
        let row = PainelSparkRow(name: "a", status: .crit, values: ["1", "2"], tones: [1: .ok])
        XCTAssertEqual(row.tone(0), .crit)
        XCTAssertEqual(row.tone(1), .ok)
        XCTAssertEqual(PainelSparkRow(name: "b", status: .info, values: ["1"]).tone(0), .ok)
    }

    func testEventsProblemsFirstKeepingOrder() {
        let ev = [PainelEvent(status: .ok, title: "1", trailing: ""), PainelEvent(status: .crit, title: "2", trailing: ""),
                  PainelEvent(status: .info, title: "3", trailing: ""), PainelEvent(status: .warn, title: "4", trailing: "")]
        XCTAssertEqual(PainelEvent.ordered(ev).map(\.title), ["2", "4", "1", "3"])
    }

    func testComponentsProblemsFirst() {
        let c = [PainelComponent("a"), PainelComponent("b", status: .warn), PainelComponent("c")]
        XCTAssertEqual(PainelComponent.ordered(c).map(\.name), ["b", "a", "c"])
    }

    func testPipelineStatus() {
        XCTAssertEqual(PainelPipeline(repo: "r", branch: "b", workflow: "w", state: .failed, age: "").status, .crit)
        XCTAssertEqual(PainelPipeline(repo: "r", branch: "b", workflow: "w", state: .running, age: "").status, .info)
    }

    func testLatencySharesPutFailuresOnTop() {
        let s = PainelStatusSpark.shares([100, nil, 200], threshold: 100)
        XCTAssertEqual(s, [0.5, 1, 1])
        // The threshold keeps a quiet line low.
        XCTAssertEqual(PainelStatusSpark.shares([30], threshold: 1000), [0.05])
        XCTAssertEqual(PainelStatusSpark.shares([0, 10], threshold: nil), [0, 1])
    }
}

final class UptimeTests: XCTestCase {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()
    var now: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))! }
    func daysAgo(_ n: Int) -> Date { cal.date(byAdding: .day, value: -n, to: now)! }

    func testIncidentsPaintTheirDaysAndMajorWins() {
        let d = PainelUptimeDays.build([
            PainelIncidentSpan(start: daysAgo(3), end: daysAgo(2), impact: .minor),
            PainelIncidentSpan(start: daysAgo(2), end: daysAgo(2), impact: .major),
            PainelIncidentSpan(start: daysAgo(0), impact: .minor),
            PainelIncidentSpan(start: daysAgo(10), end: daysAgo(10), impact: .none),
        ], count: 10, now: now, calendar: cal)
        XCTAssertEqual(d.days.count, 10)
        XCTAssertEqual(d.days[9], .minor)   // today, still open
        XCTAssertEqual(d.days[7], .major)
        XCTAssertEqual(d.days[6], .minor)
        XCTAssertEqual(d.days[5], .clear)
        XCTAssertEqual(d.bad, 3)
        XCTAssertEqual(d.known, 10)
    }

    func testOldIncidentsAreIgnoredAndCoverageMarksUnknownDays() {
        let d = PainelUptimeDays.build([PainelIncidentSpan(start: daysAgo(200), end: daysAgo(150), impact: .major)],
                                       count: 90, now: now, coverageFrom: daysAgo(29), calendar: cal)
        XCTAssertEqual(d.bad, 0)
        XCTAssertEqual(d.known, 30)
        XCTAssertEqual(d.days.first, .unknown)
        XCTAssertEqual(d.days.last, .clear)
    }
}

final class HealthMathTests: XCTestCase {
    func testDayRowScalesAgainstItsRowWithAFloor() {
        let row = PainelDayRow(icon: "x", title: "t", value: "", caption: "", floor: 60,
                               cells: [PainelDayCell(30), PainelDayCell(nil), PainelDayCell(120), PainelDayCell(0)])
        XCTAssertEqual(row.scaleMax, 120)
        XCTAssertEqual(row.fraction(0), 0.25)
        XCTAssertEqual(row.fraction(1), 0)
        XCTAssertEqual(row.fraction(2), 1)
        XCTAssertEqual(row.fraction(3), 0)
        XCTAssertEqual(row.fraction(9), 0)
        let quiet = PainelDayRow(icon: "x", title: "t", value: "", caption: "", floor: 60, cells: [PainelDayCell(30)])
        XCTAssertEqual(quiet.fraction(0), 0.5)
    }

    func testDayHeightsSplitByWeight() {
        XCTAssertEqual(PainelDayLayout.heights(total: 110, header: 10, weights: [0.4, 0.3, 0.3]), [40, 30, 30])
        XCTAssertEqual(PainelDayLayout.heights(total: 100, header: 0, weights: [0, 0]), [50, 50])
        XCTAssertEqual(PainelDayLayout.heights(total: 5, header: 10, weights: [1]), [0])
    }

    func testShares() {
        XCTAssertEqual(PainelShare.shares([.init("a", value: 30), .init("b", value: 90)]), [0.25, 0.75])
        XCTAssertEqual(PainelShare.shares([.init("a", value: 0)]), [0])
        XCTAssertEqual(PainelShare("a", value: 1234).text, "1.234")
    }

    func testSegmentLayoutSpansTheWhole() {
        let t = Date(timeIntervalSince1970: 0)
        let segs = [PainelSegment(start: t, end: t.addingTimeInterval(30), category: 0),
                    PainelSegment(start: t.addingTimeInterval(30), end: t.addingTimeInterval(120), category: 1)]
        let lay = PainelSegment.layout(segs)
        XCTAssertEqual(lay[0].x, 0)
        XCTAssertEqual(lay[0].width, 0.25)
        XCTAssertEqual(lay[1].x, 0.25)
        XCTAssertEqual(lay[1].width, 0.75)
        XCTAssertTrue(PainelSegment.layout([]).isEmpty)
    }

    func testGaugeAngleAndRingLaps() {
        XCTAssertEqual(PainelGaugeMath.angle(20, low: 20, high: 100), 180)
        XCTAssertEqual(PainelGaugeMath.angle(60, low: 20, high: 100), 270)
        XCTAssertEqual(PainelGaugeMath.angle(500, low: 20, high: 100), 360)
        XCTAssertEqual(PainelGaugeMath.angle(5, low: 10, high: 10), 180)
        XCTAssertEqual(PainelGaugeMath.laps(0.5).first, 0.5)
        XCTAssertEqual(PainelGaugeMath.laps(1.25).second, 0.25, accuracy: 1e-9)
        XCTAssertEqual(PainelGaugeMath.laps(3).second, 1)
        XCTAssertEqual(PainelGaugeMath.laps(.nan).first, 0)
    }

    func testBucketsAverageHoursAndDownsample() {
        let base = Date(timeIntervalSince1970: 3600 * 1000)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let pts = [PainelPoint(base, 10), PainelPoint(base.addingTimeInterval(600), 20),
                   PainelPoint(base.addingTimeInterval(3600), 50), PainelPoint(base.addingTimeInterval(3700), .nan)]
        let hours = PainelBuckets.hourly(pts, calendar: cal)
        XCTAssertEqual(hours.map(\.v), [15, 50])
        let many = (0..<100).map { PainelPoint(base.addingTimeInterval(Double($0)), Double($0)) }
        let ds = PainelBuckets.downsample(many, into: 10)
        XCTAssertEqual(ds.count, 10)
        XCTAssertEqual(ds.first?.v, 4.5)
        XCTAssertTrue(PainelBuckets.downsample([], into: 5).isEmpty)
        XCTAssertEqual(PainelBuckets.nearest(many, to: base.addingTimeInterval(41.4)), 41)
    }

    func testBarSeriesRange() {
        let below = PainelBarSeries.range([50, 60], baseline: .belowMin, domain: nil)
        XCTAssertLessThan(below.lowerBound, 50)
        XCTAssertGreaterThan(below.upperBound, 60)
        XCTAssertEqual(PainelBarSeries.range([12, 87], baseline: .zero, domain: nil), 0...100)
        XCTAssertEqual(PainelBarSeries.range([1], baseline: .zero, domain: 0...5), 0...5)
    }

    func testTimeLabels() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let d = cal.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 8, minute: 5))!
        XCTAssertEqual(PainelTimeLabel.text(d, unit: .hour, calendar: cal), "08")
        XCTAssertEqual(PainelTimeLabel.text(d, unit: .minute, calendar: cal), "08:05")
        XCTAssertEqual(PainelTimeLabel.text(d, unit: .day, calendar: cal), "03/12")
    }

    func testThemesKeepOneAccentFirstInThePalette() {
        XCTAssertEqual(PainelTheme.dark.colors.palette.first, PainelTheme.dark.colors.accent)
        XCTAssertEqual(PainelTheme.light.colors.palette.first, PainelTheme.light.colors.accent)
    }

    func testHeatmapLevels() {
        XCTAssertEqual(PainelHeatmap.level(0, low: 0, high: 10, levels: 5), 0)
        XCTAssertEqual(PainelHeatmap.level(10, low: 0, high: 10, levels: 5), 4)
        XCTAssertEqual(PainelHeatmap.level(5, low: 5, high: 5, levels: 5), 4)
    }

    func testDonutSegmentsSplitTheTurnWithGaps() {
        let segs = PainelDonut<EmptyView>.segments([1, 1, 2], total: nil, gap: 0, capTurns: 0)
        XCTAssertEqual(segs.map(\.start), [0, 0.25, 0.5])
        XCTAssertEqual(segs.last?.end, 1)
        let gapped = PainelDonut<EmptyView>.segments([1, 1], total: nil, gap: 0.1, capTurns: 0)
        XCTAssertGreaterThan(gapped[0].start, 0)
        XCTAssertLessThan(gapped[0].end, 0.5)
    }

    func testThemePaletteWraps() {
        let c = PainelTheme.light.colors
        XCTAssertEqual(c.series(index: c.palette.count), c.series(index: 0))
        XCTAssertEqual(c.series(index: -1), c.series(index: c.palette.count - 1))
    }
}
