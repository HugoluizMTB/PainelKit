import SwiftUI
import XCTest
@testable import PainelKit

/// The words and numbers the widgets write on their own follow the host.
final class LocaleTests: XCTestCase {
    private let posix = Locale(identifier: "en_US_POSIX")

    func testADeltaReadsInTheHostsWordsAndLocale() {
        let up = PainelDelta(change: 0.21, percent: 29.2, window: "59m")
        XCTAssertEqual(up.text(connector: PainelStrings.english.during, locale: posix), "0.21 (29.2%) in 59m")
        XCTAssertEqual(up.text(), "0,21 (29,2%) em 59m")
    }

    func testNumbersFollowTheLocaleGiven() {
        XCTAssertEqual(PainelFormat.compact(2048, locale: posix), "2048")
        XCTAssertEqual(PainelFormat.compact(2048), "2.048")
        XCTAssertEqual(PainelFormat.compact(1.5, locale: posix), "1.50")
        XCTAssertEqual(PainelFormat.percent(4.1, locale: posix), "4.1%")
        XCTAssertEqual(PainelFormat.ms(1200, locale: posix), "1.2 s")
        XCTAssertEqual(PainelShare("cpu", value: 1.5, locale: posix).text, "1.50")
        XCTAssertEqual(PainelFormat.age(10, now: PainelStrings.english.now), "now")
    }

    func testEnglishHasTheWordsTheWidgetsWrite() {
        let s = PainelStrings.english
        XCTAssertEqual(s.linesShown(3, 120), "3 of 120 lines")
        XCTAssertEqual([s.maximum, s.minimum, s.latest, s.filter], ["max", "min", "last", "Filter"])
        XCTAssertEqual([s.on, s.off, s.today, s.yesterday], ["On", "Off", "today", "yesterday"])
        XCTAssertEqual(s.daysAgo(1), "1 day ago")
        XCTAssertEqual(s.daysAgo(4), "4 days ago")
        XCTAssertEqual(s.nothingYet, "Nothing yet.")
        XCTAssertEqual(PainelStrings.portuguese.linesShown(3, 120), "3 de 120 linhas")
    }

    func testTheTrendSummaryUsesTheHostsWords() {
        let t = Date(timeIntervalSince1970: 0)
        let points = [PainelPoint(t, 3), PainelPoint(t.addingTimeInterval(60), 9), PainelPoint(t.addingTimeInterval(120), 5)]
        XCTAssertEqual(summary(points, strings: .english, format: { String(Int($0)) }), "min 3, max 9, last 5")
    }
}
