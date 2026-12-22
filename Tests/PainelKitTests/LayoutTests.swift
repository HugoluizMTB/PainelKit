import XCTest
@testable import PainelKit

final class LayoutTests: XCTestCase {
    func testColumnsFromWidth() {
        XCTAssertEqual(PainelFlowGrid.columns(width: 744, minColumnWidth: 320, maxColumns: 6, spacing: 12), 2)
        XCTAssertEqual(PainelFlowGrid.columns(width: 2504, minColumnWidth: 320, maxColumns: 6, spacing: 12), 6)
        XCTAssertEqual(PainelFlowGrid.columns(width: 200, minColumnWidth: 320, maxColumns: 6, spacing: 12), 1)
        XCTAssertEqual(PainelFlowGrid.columns(width: .infinity, minColumnWidth: 320, maxColumns: 3, spacing: 12), 3)
    }

    func testBalanceEvensRows() {
        XCTAssertEqual(PainelFlowGrid.balance(columns: 3, items: 4), 2)
        XCTAssertEqual(PainelFlowGrid.balance(columns: 4, items: 6), 3)
        XCTAssertEqual(PainelFlowGrid.balance(columns: 3, items: 10), 3)
        XCTAssertEqual(PainelFlowGrid.balance(columns: 4, items: 4), 4)
        XCTAssertEqual(PainelFlowGrid.balance(columns: 1, items: 9), 1)
    }

    func testRowsRespectSpans() {
        let rows = PainelFlowGrid.rows(spans: [2, 1, 2, 1], columns: 3)
        XCTAssertEqual(rows.map { $0.map(\.index) }, [[0, 1], [2, 3]])
        let narrow = PainelFlowGrid.rows(spans: [2, 1], columns: 1)
        XCTAssertEqual(narrow.map { $0.map(\.span) }, [[1], [1]])
    }

    func testWidthsFillOrKeepColumns() {
        let full = PainelFlowGrid.widths(row: [1, 1], columns: 3, width: 312, spacing: 12, fill: true)
        XCTAssertEqual(full, [150, 150])
        let kept = PainelFlowGrid.widths(row: [1], columns: 3, width: 324, spacing: 12, fill: false)
        XCTAssertEqual(kept, [100])
        XCTAssertEqual(PainelFlowGrid.widths(row: [2, 1], columns: 3, width: 324, spacing: 12, fill: true), [212, 100])
    }

    func testDaySummaryWidthShrinksAndHides() {
        XCTAssertEqual(PainelDayLayout.summaryWidth(container: 1400, preferred: 154, u: 14), 154)
        XCTAssertEqual(PainelDayLayout.summaryWidth(container: 500, preferred: 154, u: 14), 140)
        XCTAssertEqual(PainelDayLayout.summaryWidth(container: 400, preferred: 154, u: 14), 0)
    }
}
