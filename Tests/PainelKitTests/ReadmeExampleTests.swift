import PainelKit
import SwiftUI
import XCTest

// The quick-start example from README.md, verbatim. If this stops compiling,
// update the README too.

// README:BEGIN
struct ServiceDashboard: View {
    let latency: [PainelPoint]
    @State private var alerts = true

    var body: some View {
        ScrollView {
            PainelFlowGrid(minColumnWidth: 280, maxColumns: 3, spacing: 12, minRowHeight: 240) {
                PainelMetricCard(icon: "timer", title: "Latency p95", meta: "last 2 h", value: "298", unit: "ms") {
                    PainelCornerMetric("avg", value: "214 ms")
                } content: {
                    PainelBarSeries(latency, baseline: .belowMin, tone: { $0 > 500 ? .warn : .ok })
                }

                PainelDeltaCard(icon: "tray.full", title: "Queue time", meta: "p50", value: "0.93", unit: "s",
                                delta: PainelDelta(from: 0.72, to: 0.93, window: "59m", upIsGood: false),
                                series: latency.map(\.v))

                PainelPanel(icon: "square.grid.2x2", title: "Services", note: "3 monitored", fill: true) {
                    PainelChipGrid([PainelChip("web"), PainelChip("api", status: .warn), PainelChip("worker", status: .crit)])
                }
            }
            PainelToggleTile(icon: "bell", title: "Alerts", onText: "On", offText: "Muted", isOn: $alerts)
                .frame(height: 72)
        }
        .padding(24)
        .painelTheme(.dark)       // or .light; omit to follow the system appearance
        .painelUnit(14)           // base size unit
        .painelStrings(.english)  // built-in widget words (Portuguese by default)
    }
}
// README:END

@MainActor
final class ReadmeExampleTests: XCTestCase {
    func testQuickStartRenders() {
        let now = Date()
        let points = (0..<40).map { PainelPoint(now.addingTimeInterval(Double($0 - 40) * 180), 200 + Double($0 % 7) * 15) }
        let renderer = ImageRenderer(content: ServiceDashboard(latency: points).frame(width: 900, height: 700).painelStill())
        XCTAssertNotNil(renderer.cgImage)
    }

    func testReadmeContainsTheExample() throws {
        let here = URL(fileURLWithPath: #filePath)
        let source = try String(contentsOf: here, encoding: .utf8)
        let readme = try String(contentsOf: here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("README.md"), encoding: .utf8)
        let begin = source.range(of: "// README:BEGIN\n")!.upperBound
        let end = source.range(of: "// README:END")!.lowerBound
        XCTAssertTrue(readme.contains(String(source[begin..<end])), "README quick start is out of sync with ReadmeExampleTests.swift")
    }
}

/// The theming snippets from the README.
@MainActor
final class ReadmeThemingTests: XCTestCase {
    func testCustomThemeAndGrid() {
        var theme = PainelTheme.dark
        theme.colors.accent = Color(hex: 0x34D399)
        theme.colors.palette[0] = theme.colors.accent
        let view = PainelFlowGrid(minColumnWidth: 300, maxColumns: 4, spacing: 12, minRowHeight: 260) {
            Color.red
            Color.green.painelSpan(2)
            Color.blue
        }
        .painelTheme(theme)
        .painelUnit(13)
        XCTAssertNotNil(ImageRenderer(content: view.frame(width: 800)).cgImage)
    }
}
