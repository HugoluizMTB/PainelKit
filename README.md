# PainelKit

SwiftUI dashboard widgets and charts for macOS, in a single observability-dashboard style.

![PainelKit gallery, dark](docs/images/metrics-dark.png)

PainelKit gives a Mac app the building blocks of a status or metrics screen: metric cards, trend and bar charts,
gauges, status tables, log viewers, uptime strips and a set of general-purpose charts. All of them share one look:
near-black cards with a hairline border in dark mode, zinc in light mode, a small muted header row, large tabular
numbers, and colour used only for status (ok, info, warn, crit) plus one accent per chart.

The full gallery is in [docs/images/gallery-dark.png](docs/images/gallery-dark.png) and
[docs/images/gallery-light.png](docs/images/gallery-light.png).

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Quick start](#quick-start)
- [Components](#components)
- [Theming](#theming)
- [Layout and responsiveness](#layout-and-responsiveness)
- [Motion and accessibility](#motion-and-accessibility)
- [Gallery app](#gallery-app)
- [Testing](#testing)
- [Contributing](#contributing)
- [License](#license)

## Features

- About 45 views: cards, metric widgets, status widgets, controls and charts.
- One design language across every component, with light and dark themes from one set of tokens.
- Status colours carry meaning; everything else stays neutral, with a single accent per chart.
- Adaptive layout: `PainelFlowGrid` picks the column count from the available width; tables drop secondary
  columns, headers and chip grids reflow when space is short.
- Hover to inspect values and click to pin them on the time-series charts.
- Eased entrances and value changes that turn off under Reduce Motion.
- Tabular digits everywhere, accessibility labels and values on charts and rows.
- SwiftUI and Swift Charts only. No other dependencies.

## Requirements

- macOS 14 or later (on macOS 14 the spinning glyph of a running action or pipeline stays still)
- Swift 6 (Xcode 16 or later)

## Installation

Add the package with Swift Package Manager.

In `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/HugoluizMTB/PainelKit.git", from: "0.2.0")
],
targets: [
    .target(name: "YourApp", dependencies: ["PainelKit"])
]
```

In Xcode: File > Add Package Dependencies, then enter `https://github.com/HugoluizMTB/PainelKit.git`.

## Quick start

```swift
import PainelKit
import SwiftUI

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
```

This exact code is compiled and rendered by the test suite (`Tests/PainelKitTests/ReadmeExampleTests.swift`).

Numbers are formatted by the caller: the widgets display the strings you pass. `PainelFormat` has helpers
(`compact`, `decimal`, `percent`, `ms`, `clock`) that default to Brazilian Portuguese formatting (decimal comma);
pass a `Locale` where your app needs another one. The numbers a widget writes on its own (axis ticks, scale ends,
hover tags, accessibility values) use `.painelLocale(_:)`, or the `format:` closure the chart takes.

## Components

Screenshots per section, dark and light:

| Section | Dark | Light |
| --- | --- | --- |
| Metrics | [metrics-dark](docs/images/metrics-dark.png) | [metrics-light](docs/images/metrics-light.png) |
| Periods | [periods-dark](docs/images/periods-dark.png) | [periods-light](docs/images/periods-light.png) |
| Controls | [controls-dark](docs/images/controls-dark.png) | [controls-light](docs/images/controls-light.png) |
| Status and tables | [status-dark](docs/images/status-dark.png) | [status-light](docs/images/status-light.png) |
| Charts | [charts-dark](docs/images/charts-dark.png) | [charts-light](docs/images/charts-light.png) |

### Containers and layout

| Component | Description |
| --- | --- |
| `PainelPanel` | Card with the standard header row (icon, title, right-aligned note); tinted when its status is warn or crit. |
| `PainelMetricCard` | Panel with a large value and unit, an optional corner metric and any content below. |
| `PainelBigValue` | Large tabular number with a small unit on the same baseline; scales down instead of clipping. |
| `PainelSideStat`, `PainelCornerMetric` | Small label and value pairs for the side or corner of a card. |
| `PainelIcon`, `PainelDivider` | SF Symbol in a fixed box, and a hairline separator. |
| `PainelFlowGrid` | Adaptive card grid: columns from width, column spans, shared row heights. |

### Metrics ([dark](docs/images/metrics-dark.png), [light](docs/images/metrics-light.png))

| Component | Description |
| --- | --- |
| `PainelAreaTrend` | Line over a soft area for a value over time, with hover scrub and click to pin. |
| `PainelBarSeries` | Bars over time, dense or binned by hour/day, from zero or from just below the minimum; bars can take a status colour by value. |
| `PainelProgressRing` | Progress ring with any content in the middle; a second lap shows overflow past 100%. |
| `PainelRingStats` | Progress ring with the percentage inside and stats beside it. |
| `PainelBreakdown` | Parts of a whole as thin bars with amounts, optionally with a timeline strip. |
| `PainelTimelineStrip` | Stretches of time coloured by category, with start and end times. |
| `PainelArcGauge` | Half-circle gauge with optional coloured zones, a needle, status text and note. |

### Periods ([dark](docs/images/periods-dark.png), [light](docs/images/periods-light.png))

| Component | Description |
| --- | --- |
| `PainelDayColumns` | Rows of metrics by day: a summary column and one bar column per day, current day highlighted. |

### Controls and details ([dark](docs/images/controls-dark.png), [light](docs/images/controls-light.png))

| Component | Description |
| --- | --- |
| `PainelDeltaCard` | Metric card with a change line ("0.21 (29.2%) in 59m") coloured by whether up is good, and a sparkline along the bottom. |
| `PainelRangeTrend` | Area trend with a range selector (for example 1h / 24h / 7d), current value, and max/min on the right edge. |
| `PainelSegmented` | Small segmented control drawn in SwiftUI. |
| `PainelChipGrid` | Counts per status, then a grid of status chips (one to three columns by width); `limit` ends with a "+N" chip, `counts: false` drops the counts. |
| `PainelLogViewer` | Monospaced log lines (source, time, level, message) with a filter, highlighted matches and tinted ERROR/WARN badges. `PainelLogLine.parse` reads a raw line; `filterable: false`, `summary` and `marks` show lines another filter already picked. |
| `PainelActionTile` | Large button with idle, running, done and failed states. |
| `PainelToggleTile`, `PainelSwitch` | On/off tile with a status dot, and the switch it uses; `PainelSwitch(state: nil)` draws a state not known yet. |
| `PainelUptimeRow` | Uptime percentage next to an inline day strip. |

### Status and tables ([dark](docs/images/status-dark.png), [light](docs/images/status-light.png))

| Component | Description |
| --- | --- |
| `PainelStatusHeader` | Overall status line with title, subtitle, legend and clock; wraps on narrow widths. |
| `PainelSparkTable` | Dense table of monitored things with sparkline, value columns and status; drops columns when narrow. |
| `PainelStatusSpark` | Status sparkline where failed samples show as dots. |
| `PainelUptimeStrip` | 90-day strip of day states with hover detail; `PainelStripWords` names ticks that are not days. |
| `PainelProviderCard` | Third-party status page in a card: strip, components, open incident, source. |
| `PainelEventList`, `PainelStatusLine` | Status event rows with icon, text and trailing time. |
| `PainelPipelineList` | CI runs: failed, running and passed. |
| `PainelNumericTable` | Compact numeric table with tones per cell and an optional footer; drops trailing columns when narrow. |
| `PainelStatusLegend` | One legend entry for the status colours. |

### Charts ([dark](docs/images/charts-dark.png), [light](docs/images/charts-light.png))

| Component | Description |
| --- | --- |
| `PainelDonut` | Donut or pie with selectable slices and optional centre content. |
| `PainelRings` | Concentric progress rings. |
| `PainelColumns` | Grouped, stacked, diverging, range or tracked columns, with optional reference line. |
| `PainelLines` | Multi-series lines, smooth or straight, with point markers. |
| `PainelCurve` | XY curve with gradient stroke. |
| `PainelStream` | Stacked areas or streamgraph. |
| `PainelHatchedBand` | Min/max band with hatching and a pinned value. |
| `PainelBrush` | Overview chart with a draggable range selection. |
| `PainelHBars` | Horizontal bars, as tracks or a staircase. |
| `PainelHeatmap` | Grid heatmap with a less/more legend; `square: false` stretches the cells to the frame. |
| `PainelRing`, `PainelMeter`, `PainelSparkline` | Small marks for inline use. |
| `PainelLegend` | Clickable legend that can drive chart selection. |

## Theming

All visual tokens live in `PainelTheme`: colours (surfaces, text levels, track and grid, status colours, accent,
palette), radii, spacing, type scale and motion curves. Two themes ship with the package:

- `PainelTheme.dark`: the observability style, near-black cards with hairline borders.
- `PainelTheme.light`: the same structure on zinc greys.

```swift
SomeDashboard()
    .painelTheme(.light)   // force a theme; pass nil (or omit) to follow the color scheme
    .painelUnit(13)        // every size is a multiple of this unit (default 14)
```

To make your own theme, copy one and change its tokens:

```swift
var theme = PainelTheme.dark
theme.colors.accent = Color(hex: 0x34D399)
theme.colors.palette[0] = theme.colors.accent
```

Built-in words (status names, "days", "failed", the log viewer's line count and filter, "max"/"min" on a range
trend, on/off, "today"/"yesterday" on an uptime strip and so on) come from `PainelStrings`. Portuguese is the
default; use `.painelStrings(.english)` or build your own `PainelStrings` value. Numbers the widgets write on their
own follow `.painelLocale(_:)` (pt_BR by default):

```swift
SomeDashboard()
    .painelStrings(.english)
    .painelLocale(Locale(identifier: "en_US_POSIX"))   // 2048, 1.5 instead of 2.048, 1,5
```

## Layout and responsiveness

Widgets size to the space they are given. For pages of cards use `PainelFlowGrid`:

```swift
PainelFlowGrid(minColumnWidth: 300, maxColumns: 4, spacing: 12, minRowHeight: 260) {
    CardA()
    CardB().painelSpan(2)   // takes two columns when there are at least two
    CardC()
}
```

- The column count is the number of `minColumnWidth` columns that fit, capped at `maxColumns`.
- Rows are balanced (four cards in three columns become two rows of two).
- Every card in a row gets the row's height; a short last row stretches to the full width.

Inside cards, `PainelSparkTable` and `PainelNumericTable` drop trailing columns when narrow, `PainelStatusHeader`
moves its legend and clock under the title, `PainelChipGrid` goes from three columns to one, `PainelDayColumns`
shrinks and then hides its summary column, and chart axis labels skip values that would overlap.

## Motion and accessibility

- Entrances, value changes, needles and rings animate with short eased curves. With Reduce Motion on they appear in
  their final state; `.painelStill()` does the same, which is useful for snapshots and previews.
- Numbers use tabular (monospaced) digits so columns line up and values do not jitter.
- Charts expose an accessibility label and a value summary (min, max, last); table rows and status lines are combined
  into single accessibility elements with readable values.
- Status is never colour alone: each state has its own SF Symbol.

## Gallery app

The package includes `PainelGallery`, an app that shows every component with invented sample data.

```sh
swift run PainelGallery                # resizable window, light theme, with a light/dark switch
swift run PainelGallery --dark         # start in dark
```

It can also render offscreen to a PNG without opening a window:

```sh
swift run PainelGallery --snap out.png [--dark] [--section metrics|periods|controls|status|charts] \
    [--width 1440] [--height 900] [--scale 2]
```

| Flag | Meaning |
| --- | --- |
| `--snap <path>` | Render to a PNG and exit. |
| `--dark` | Use the dark theme. |
| `--section <name>` | Render one section only. |
| `--width <pt>` | Page width in points (default 1560). |
| `--height <pt>` | Clip the page to this height. |
| `--scale <n>` | Pixel scale (default 2). |

## Testing

```sh
swift build
swift test
```

The tests cover scales and formatting, the layout maths of `PainelFlowGrid`, the models behind the widgets, and the
quick-start example in this README.

## Contributing

Issues and pull requests are welcome. Please keep changes in the existing style: tokens from `PainelTheme` instead of
literal colours, sizes as multiples of the unit, colour only for status or the single accent, and Reduce Motion
respected. Run `swift test` and check the gallery in light and dark (`--snap` at a few widths) before opening a pull
request.

## License

PainelKit is available under the MIT license. See [LICENSE](LICENSE).
