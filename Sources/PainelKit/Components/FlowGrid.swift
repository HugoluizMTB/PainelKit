import SwiftUI

/// A responsive grid for cards: the column count comes from the width it is
/// given (`minColumnWidth`, at most `maxColumns`), items flow into rows, an
/// item can span columns (`.painelSpan(2)`), every item in a row gets the row's
/// height (the tallest item, at least `minRowHeight`), and a short last row
/// stretches its items to the full width so there is no hole at the end.
public struct PainelFlowGrid: Layout {
    public var minColumnWidth: CGFloat
    public var maxColumns: Int
    public var spacing: CGFloat
    public var minRowHeight: CGFloat
    public var fillLastRow: Bool
    public var balanced: Bool

    /// `balanced` evens the rows out (4 items in 3 columns become 2 + 2, not 3 + 1).
    public init(minColumnWidth: CGFloat = 280, maxColumns: Int = 4, spacing: CGFloat = 12,
                minRowHeight: CGFloat = 0, fillLastRow: Bool = true, balanced: Bool = true) {
        self.minColumnWidth = max(1, minColumnWidth)
        self.maxColumns = max(1, maxColumns)
        self.spacing = spacing
        self.minRowHeight = minRowHeight
        self.fillLastRow = fillLastRow
        self.balanced = balanced
    }

    /// Fewer columns when that makes the rows even: the fewest columns that still need the same number of rows.
    public static func balance(columns: Int, items: Int) -> Int {
        guard columns > 1, items > columns else { return columns }
        let rows = (items + columns - 1) / columns
        return (items + rows - 1) / rows
    }

    /// How many columns fit in `width`.
    public static func columns(width: CGFloat, minColumnWidth: CGFloat, maxColumns: Int, spacing: CGFloat) -> Int {
        guard width.isFinite, width > 0 else { return maxColumns }
        let n = Int(((width + spacing) / (minColumnWidth + spacing)).rounded(.down))
        return min(max(1, n), max(1, maxColumns))
    }

    /// Items packed into rows: each row is a list of (item, span), spans clamped to `columns`.
    public static func rows(spans: [Int], columns: Int) -> [[(index: Int, span: Int)]] {
        var out: [[(index: Int, span: Int)]] = []
        var row: [(index: Int, span: Int)] = []
        var used = 0
        for (i, raw) in spans.enumerated() {
            let s = min(max(1, raw), columns)
            if used + s > columns, !row.isEmpty {
                out.append(row)
                row = []
                used = 0
            }
            row.append((i, s))
            used += s
        }
        if !row.isEmpty { out.append(row) }
        return out
    }

    /// Item widths of one row: by span, and stretched to the full width when the row is short and `fill` is set.
    public static func widths(row spans: [Int], columns: Int, width: CGFloat, spacing: CGFloat, fill: Bool) -> [CGFloat] {
        let used = spans.reduce(0, +)
        let slots = fill ? max(used, 1) : columns
        let cell = (width - spacing * CGFloat(slots - 1)) / CGFloat(slots)
        return spans.map { s in max(0, cell * CGFloat(s) + spacing * CGFloat(s - 1)) }
    }

    private struct Plan {
        var rows: [[(index: Int, span: Int)]]
        var widths: [[CGFloat]]
        var heights: [CGFloat]
        var width: CGFloat
    }

    private func plan(_ proposal: ProposedViewSize, _ subviews: Subviews) -> Plan {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
            ?? (minColumnWidth * CGFloat(maxColumns) + spacing * CGFloat(maxColumns - 1))
        let spans = subviews.map { $0[PainelSpan.self] }
        var cols = Self.columns(width: width, minColumnWidth: minColumnWidth, maxColumns: maxColumns, spacing: spacing)
        if balanced, spans.allSatisfy({ $0 == 1 }) { cols = Self.balance(columns: cols, items: spans.count) }
        let rows = Self.rows(spans: spans, columns: cols)
        var widths: [[CGFloat]] = []
        var heights: [CGFloat] = []
        for (r, row) in rows.enumerated() {
            let spans = row.map(\.span)
            let full = spans.reduce(0, +) >= cols
            let fill = full || (fillLastRow && r == rows.count - 1) || (r < rows.count - 1)
            let w = Self.widths(row: spans, columns: cols, width: width, spacing: spacing, fill: fill)
            widths.append(w)
            let h = zip(row, w).map { item, w in subviews[item.index].sizeThatFits(ProposedViewSize(width: w, height: nil)).height }.max() ?? 0
            heights.append(max(minRowHeight, h))
        }
        return Plan(rows: rows, widths: widths, heights: heights, width: width)
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let p = plan(proposal, subviews)
        let h = p.heights.reduce(0, +) + spacing * CGFloat(max(0, p.heights.count - 1))
        return CGSize(width: p.width, height: h)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let p = plan(ProposedViewSize(width: bounds.width, height: proposal.height), subviews)
        var y = bounds.minY
        for (r, row) in p.rows.enumerated() {
            var x = bounds.minX
            for (k, item) in row.enumerated() {
                let w = p.widths[r][k]
                subviews[item.index].place(at: CGPoint(x: x, y: y), anchor: .topLeading,
                                           proposal: ProposedViewSize(width: w, height: p.heights[r]))
                x += w + spacing
            }
            y += p.heights[r] + spacing
        }
    }
}

/// How many columns an item takes in a `PainelFlowGrid`.
public struct PainelSpan: LayoutValueKey {
    public static let defaultValue = 1
}

extension View {
    /// Columns this item spans in a `PainelFlowGrid` (clamped to the columns there are).
    public func painelSpan(_ columns: Int) -> some View {
        layoutValue(key: PainelSpan.self, value: columns)
    }
}
