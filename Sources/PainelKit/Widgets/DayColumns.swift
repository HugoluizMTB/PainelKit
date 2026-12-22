import SwiftUI

/// Periods side by side in rows: each row's icon, label, total and caption on
/// the left, then one column per period with its value on top, a bar sized
/// against the row, and a caption under it. The current period is washed;
/// hovering a column washes it and lifts its labels. Sits inside a panel.
public struct PainelDayColumns: View {
    @Environment(\.painelUnit) private var u
    @Themed private var theme
    @Entrance private var progress
    @State private var hovered: Int?
    var days: [PainelDayHeader]
    var rows: [PainelDayRow]
    var summaryWidth: CGFloat

    /// `summaryWidth` is in units of `u`.
    public init(days: [PainelDayHeader], rows: [PainelDayRow], summaryWidth: CGFloat = 11) {
        self.days = days
        self.rows = rows
        self.summaryWidth = summaryWidth
    }

    public var body: some View {
        GeometryReader { g in
            let head = u * 2.6
            let heights = PainelDayLayout.heights(total: g.size.height, header: head, weights: rows.map(\.weight))
            // The summary column shrinks with the container and goes away when it is narrow.
            let side = PainelDayLayout.summaryWidth(container: g.size.width, preferred: u * summaryWidth, u: u)
            HStack(alignment: .top, spacing: side > 0 ? u : 0) {
                if side > 0 {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: head)
                    ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                        summary(row).frame(height: heights[i], alignment: .topLeading)
                            .overlay(alignment: .top) { if i > 0 { PainelDivider() } }
                    }
                }
                .frame(width: side, alignment: .topLeading)
                }
                HStack(spacing: u * 0.4) {
                    ForEach(Array(days.enumerated()), id: \.offset) { d, day in
                        column(d, day: day, heights: heights, head: head)
                    }
                }
            }
        }
        .frame(minHeight: u * 16)
        .enterProgress($progress, key: rows.count * 100 + days.count, duration: 0.9)
        .accessibilityElement(children: .contain)
    }

    private func summary(_ row: PainelDayRow) -> some View {
        VStack(alignment: .leading, spacing: u * 0.2) {
            HStack(spacing: u * 0.4) {
                PainelIcon(row.icon, size: 1.0, color: theme.colors.muted)
                Text(row.title)
            }
            .font(theme.captionFont(u)).foregroundStyle(theme.colors.muted)
            Text(row.value).font(theme.number(u, 1.9, .medium)).foregroundStyle(theme.colors.strong)
                .lineLimit(1).minimumScaleFactor(0.6)
                .contentTransition(.numericText()).settles(row.value)
            Text(row.caption).font(theme.captionFont(u)).foregroundStyle(theme.colors.muted).lineLimit(1)
        }
        .padding(.top, u * 0.6)
        .accessibilityElement(children: .combine)
    }

    private func column(_ d: Int, day: PainelDayHeader, heights: [CGFloat], head: CGFloat) -> some View {
        let lit = day.isCurrent || hovered == d
        return VStack(spacing: 0) {
            VStack(spacing: 0) {
                Text(day.title).font(theme.font(u, 1, .medium)).foregroundStyle(lit ? theme.colors.strong : theme.colors.muted)
                if !day.sub.isEmpty { Text(day.sub).font(theme.captionFont(u)).foregroundStyle(theme.colors.faint) }
            }
            .frame(height: head)
            ForEach(Array(rows.enumerated()), id: \.offset) { r, row in
                let cell = d < row.cells.count ? row.cells[d] : PainelDayCell(nil)
                DayCellView(cell: cell, frac: row.fraction(d) * staggered(progress, index: d + r, step: 0.045),
                            color: cell.status.isProblem ? cell.status.color(theme) : row.color ?? theme.colors.accent,
                            height: heights[r], u: u, lit: lit)
                    .overlay(alignment: .top) { if r > 0 { PainelDivider() } }
            }
        }
        .frame(maxWidth: .infinity)
        .background(day.isCurrent ? theme.colors.highlight : hovered == d ? theme.colors.highlight.opacity(0.7) : .clear,
                    in: RoundedRectangle(cornerRadius: u * theme.radii.row, style: .continuous))
        .contentShape(Rectangle())
        .onHover { inside in withAnimation(theme.motion.quick) { hovered = inside ? d : (hovered == d ? nil : hovered) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(day.title) \(day.sub)")
        .accessibilityValue(rows.map { row in "\(row.title): \(d < row.cells.count ? row.cells[d].text ?? "—" : "—")" }.joined(separator: ", "))
    }
}

private struct DayCellView: View {
    @Themed private var theme
    var cell: PainelDayCell
    var frac: Double
    var color: Color
    var height: CGFloat
    var u: CGFloat
    var lit: Bool

    var body: some View {
        let empty = cell.value == nil
        VStack(spacing: u * 0.3) {
            Text(cell.text ?? "—")
                .font(theme.number(u, 1, empty ? .regular : .medium))
                .foregroundStyle(empty ? theme.colors.faint : lit ? theme.colors.strong : theme.colors.text)
                .lineLimit(1).minimumScaleFactor(0.7)
                .contentTransition(.numericText())
            GeometryReader { r in
                let h = max(empty || (cell.value ?? 0) <= 0 ? 0 : u * 0.3, r.size.height * min(1, frac))
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: u * 0.25, style: .continuous)
                            .fill(cell.part == nil ? color : color.opacity(0.28))
                        if let p = cell.part {
                            RoundedRectangle(cornerRadius: u * 0.25, style: .continuous)
                                .fill(color).frame(height: h * min(1, max(0, p)))
                        }
                    }
                    .frame(width: min(r.size.width * 0.42, u * 2.6), height: h)
                }
                .frame(maxWidth: .infinity)
                .background(alignment: .bottom) { Rectangle().fill(theme.colors.grid).frame(height: 1) }
            }
            Group {
                if !cell.icons.isEmpty {
                    HStack(spacing: u * 0.3) {
                        ForEach(Array(cell.icons.enumerated()), id: \.offset) { _, icon in
                            Image(systemName: icon).font(.system(size: u * 0.85)).foregroundStyle(theme.colors.muted)
                        }
                    }
                } else {
                    Text(cell.caption ?? " ").font(theme.captionFont(u)).foregroundStyle(theme.colors.muted).lineLimit(1)
                }
            }
            .frame(height: u * 1.2)
        }
        .padding(.vertical, u * 0.45)
        .frame(height: height)
    }
}
