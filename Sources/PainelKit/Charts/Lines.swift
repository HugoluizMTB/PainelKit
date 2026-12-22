import SwiftUI

/// Lines over labels, drawn in on appear, with an optional fading area, a
/// glow and a value bubble. Hover scrubs a guide across, a click pins it.
public struct PainelLines: View {
    public enum Area: Sendable { case none, fade }

    var labels: [String]
    var series: [PainelSeries]
    var height: CGFloat
    var smooth: Bool
    var area: Area
    var glow: Bool
    var gradient: (Color, Color)?
    var dots: Bool
    var ticks: Bool
    var axis: Bool
    var every: Int
    var zero: Bool
    var fixedDomain: ClosedRange<Double>?
    var lineWidth: CGFloat
    var bubble: Bool
    var customFormat: ((Double) -> String)?
    @Environment(\.painelLocale) private var locale
    /// The caller's format, else a compact number in the host's locale.
    var format: (Double) -> String { customFormat ?? { [locale] in PainelFormat.compact($0, locale: locale) } }
    var label: String
    @Themed private var theme
    @Environment(\.painelUnit) private var u
    @State private var pick: PainelPick
    @Entrance private var progress

    public init(labels: [String], series: [PainelSeries], height: CGFloat = 160, smooth: Bool = true,
                area: Area = .none, glow: Bool = false, gradient: (Color, Color)? = nil, dots: Bool = false,
                ticks: Bool = false, axis: Bool = true, every: Int = 1, zero: Bool = false,
                domain: ClosedRange<Double>? = nil, lineWidth: CGFloat = 2, bubble: Bool = true,
                format: ((Double) -> String)? = nil, selection: Binding<Int?>? = nil,
                label: String = "") {
        self.label = label
        self.labels = labels
        self.series = series
        self.height = height
        self.smooth = smooth
        self.area = area
        self.glow = glow
        self.gradient = gradient
        self.dots = dots
        self.ticks = ticks
        self.axis = axis
        self.every = max(1, every)
        self.zero = zero
        self.fixedDomain = domain
        self.lineWidth = lineWidth
        self.bubble = bubble
        self.customFormat = format
        _pick = State(initialValue: PainelPick(external: selection))
    }

    public var body: some View {
        GeometryReader { box in
            let width = box.size.width
            let count = labels.count
            let left: CGFloat = ticks ? (u / 14) * (34) : 0
            let right: CGFloat = 4
            let top: CGFloat = bubble ? (u / 14) * (26) : 8
            let bottom: CGFloat = axis ? (u / 14) * (20) : 4
            let plotWidth = max(0, width - left - right)
            let plot = height - top - bottom
            let domain = fixedDomain.map {
                PainelDomain(min: $0.lowerBound, max: $0.upperBound,
                           ticks: PainelScale.domain([$0.lowerBound, $0.upperBound]).ticks)
            } ?? PainelScale.domain(series.flatMap(\.values), count: 3, zero: zero)
            let x: (Int) -> CGFloat = { left + (count > 1 ? CGFloat($0) / CGFloat(count - 1) * plotWidth : plotWidth / 2) }
            let y: (Double) -> CGFloat = { domain.position(of: $0, top: top, height: plot) }
            let layers = series.enumerated().map { layer, item in
                (layer: layer, item: item,
                 points: item.values.enumerated().map { CGPoint(x: x($0.offset), y: y($0.element)) },
                 color: theme.colors.series(item.color, index: layer))
            }
            let active = pick.active
            ZStack(alignment: .topLeading) {
                if ticks {
                    ForEach(domain.ticks, id: \.self) { tick in
                        Path { $0.move(to: CGPoint(x: left, y: y(tick))); $0.addLine(to: CGPoint(x: width - right, y: y(tick))) }
                            .stroke(theme.colors.grid, lineWidth: 1)
                        Text(format(tick)).font(theme.chartNumber(u, 10)).foregroundStyle(theme.colors.faint)
                            .frame(width: left - 8, alignment: .trailing).position(x: (left - 8) / 2, y: y(tick))
                    }
                }
                if area == .fade {
                    ForEach(layers, id: \.layer) { layer in
                        LineShape(points: layer.points, smooth: smooth, baseline: top + plot)
                            .fill(LinearGradient(colors: [layer.color.opacity(0.32), layer.color.opacity(0)],
                                                 startPoint: .top, endPoint: .bottom))
                            .opacity(max(0, progress * 1.4 - 0.4))
                    }
                }
                ForEach(layers, id: \.layer) { layer in
                    let path = LineShape(points: layer.points, smooth: smooth, baseline: nil)
                    let stroke = strokeStyle(layer.color, layer: layer.layer)
                    if glow {
                        path.trim(from: 0, to: progress)
                            .stroke(stroke, style: StrokeStyle(lineWidth: lineWidth + 7, lineCap: .round, lineJoin: .round))
                            .opacity(0.16)
                    }
                    path.trim(from: 0, to: progress)
                        .stroke(stroke, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                        .opacity(active != nil && layer.layer > 0 ? 0.55 : 1)
                    if dots {
                        ForEach(Array(layer.points.enumerated()), id: \.offset) { _, point in
                            Circle().fill(theme.colors.card).overlay(Circle().stroke(layer.color, lineWidth: 1.5))
                                .frame(width: 6, height: 6).position(point)
                        }
                    }
                }
                if let active, active < count {
                    let ax = x(active)
                    Path { $0.move(to: CGPoint(x: ax, y: top - 4)); $0.addLine(to: CGPoint(x: ax, y: top + plot)) }
                        .stroke(theme.colors.faint, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    ForEach(layers, id: \.layer) { layer in
                        if layer.points.indices.contains(active) {
                            Circle().fill(layer.color).overlay(Circle().stroke(theme.colors.card, lineWidth: 2))
                                .frame(width: layer.layer == 0 ? 10 : 8, height: layer.layer == 0 ? 10 : 8)
                                .position(layer.points[active])
                        }
                    }
                    if bubble, let lead = layers.first, lead.item.values.indices.contains(active) {
                        let label = format(lead.item.values[active])
                        let bubbleWidth = (u / 14) * (CGFloat(label.count) * 7 + 16)
                        Text(label).font(theme.chartNumber(u, 10.5, strong: true)).foregroundStyle(theme.colors.card)
                            .fixedSize()
                            .frame(width: bubbleWidth, height: (u / 14) * (18))
                            .background(Capsule().fill(gradient?.1 ?? lead.color))
                            .position(x: min(width - bubbleWidth / 2, max(bubbleWidth / 2, ax)), y: (u / 14) * (11))
                    }
                }
                if axis {
                    ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                        if index % every == 0 || index == active {
                            Text(label).font(theme.chartLabel(u, 10, strong: active == index))
                                .foregroundStyle(active == index ? theme.colors.strong : theme.colors.faint).fixedSize()
                                .frame(width: (u / 14) * (80), alignment: index == 0 ? .leading : index == count - 1 ? .trailing : .center)
                                .position(x: x(index) + (index == 0 ? (u / 14) * (40) : index == count - 1 ? -(u / 14) * (40) : 0),
                                          y: height - (u / 14) * (9))
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let point): pick.hovering = PainelSlot.point.index(at: point.x, left: left, width: plotWidth, count: count)
                case .ended: pick.hovering = nil
                }
            }
            .onTapGesture(coordinateSpace: .local) { point in
                pick.toggle(PainelSlot.point.index(at: point.x, left: left, width: plotWidth, count: count))
            }
        }
        .frame(height: height)
        .settles(series)
        .enterProgress($progress, key: series.count, duration: 1.0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(series.map { "\($0.name): " + $0.values.map(format).joined(separator: ", ") }.joined(separator: "; "))
    }

    private func strokeStyle(_ color: Color, layer: Int) -> LinearGradient {
        if let gradient, layer == 0 {
            return LinearGradient(colors: [gradient.0, gradient.1], startPoint: .leading, endPoint: .trailing)
        }
        return LinearGradient(colors: [color, color], startPoint: .leading, endPoint: .trailing)
    }
}

/// A smooth curve through x/y points on two value axes, coloured along its
/// height; a click picks the nearest point.
public struct PainelCurve: View {
    var points: [CGPoint]
    var height: CGFloat
    var thick: Bool
    var from: Color?
    var to: Color?
    var xUnit: String
    var yUnit: String
    var dots: Bool
    var customFormat: ((Double) -> String)?
    @Environment(\.painelLocale) private var locale
    /// The caller's format, else a compact number in the host's locale.
    var format: (Double) -> String { customFormat ?? { [locale] in PainelFormat.compact($0, locale: locale) } }
    @Themed private var theme
    @Environment(\.painelUnit) private var u
    @State private var active: Int?
    @Entrance private var progress

    public init(_ points: [CGPoint], height: CGFloat = 200, thick: Bool = false, from: Color? = nil, to: Color? = nil,
                xUnit: String = "", yUnit: String = "", dots: Bool? = nil,
                format: ((Double) -> String)? = nil) {
        self.points = points
        self.height = height
        self.thick = thick
        self.from = from
        self.to = to
        self.xUnit = xUnit
        self.yUnit = yUnit
        self.dots = dots ?? !thick
        self.customFormat = format
    }

    public var body: some View {
        GeometryReader { box in
            let width = box.size.width
            let left: CGFloat = 40, top: CGFloat = 10, bottom: CGFloat = 22, right: CGFloat = 8
            let plotWidth = max(0, width - left - right)
            let plot = height - top - bottom
            let xs = PainelScale.domain(points.map { Double($0.x) }, count: 4)
            let ys = PainelScale.domain(points.map { Double($0.y) }, count: 3, zero: true)
            let px: (Double) -> CGFloat = { left + CGFloat(($0 - xs.min) / (xs.max - xs.min)) * plotWidth }
            let py: (Double) -> CGFloat = { ys.position(of: $0, top: top, height: plot) }
            let coords = points.map { CGPoint(x: px(Double($0.x)), y: py(Double($0.y))) }
            let low = from ?? theme.colors.accent.opacity(0.45)
            let high = to ?? theme.colors.accent
            let fill = LinearGradient(colors: [low, high], startPoint: .bottom, endPoint: .top)
            let path = PainelPath.smooth(coords).trimmedPath(from: 0, to: progress)
            ZStack(alignment: .topLeading) {
                ForEach(xs.ticks, id: \.self) { tick in
                    Path { $0.move(to: CGPoint(x: px(tick), y: top)); $0.addLine(to: CGPoint(x: px(tick), y: top + plot)) }
                        .stroke(theme.colors.grid, lineWidth: 1)
                    Text("\(format(tick))\(xUnit)").font(theme.chartNumber(u, 10)).foregroundStyle(theme.colors.faint).fixedSize()
                        .position(x: px(tick), y: height - 10)
                }
                Path { $0.move(to: CGPoint(x: left, y: top + plot)); $0.addLine(to: CGPoint(x: width - right, y: top + plot)) }
                    .stroke(theme.colors.grid, lineWidth: 1)
                ForEach(ys.ticks, id: \.self) { tick in
                    Text("\(format(tick))\(yUnit)").font(theme.chartNumber(u, 10)).foregroundStyle(theme.colors.faint)
                        .lineLimit(1).fixedSize()
                        .frame(width: left - 8, alignment: .trailing).position(x: (left - 8) / 2, y: py(tick))
                }
                if thick {
                    path.stroke(fill, style: StrokeStyle(lineWidth: 22, lineCap: .round, lineJoin: .round)).opacity(0.22)
                }
                path.stroke(fill, style: StrokeStyle(lineWidth: thick ? 12 : 2.5, lineCap: .round, lineJoin: .round))
                ForEach(Array(coords.enumerated()), id: \.offset) { index, point in
                    if dots || (thick && (index == 0 || index == coords.count - 1)) {
                        Circle()
                            .fill(thick ? theme.colors.card : (Double(index) / Double(coords.count) > 0.5 ? high : low))
                            .overlay(Circle().stroke(thick ? theme.colors.strong : theme.colors.card, lineWidth: 1.5))
                            .frame(width: thick ? 8 : 7, height: thick ? 8 : 7)
                            .position(point)
                            .opacity(progress)
                    }
                }
                if let active, coords.indices.contains(active) {
                    let point = coords[active]
                    Circle().fill(theme.colors.strong).frame(width: 14, height: 14).position(point)
                    Circle().fill(theme.colors.card).frame(width: 6, height: 6).position(point)
                    Text("\(format(Double(points[active].x)))\(xUnit) · \(format(Double(points[active].y)))\(yUnit)")
                        .font(theme.chartNumber(u, 11, strong: true)).foregroundStyle(theme.colors.strong).fixedSize()
                        .position(x: point.x > width - 90 ? point.x - 60 : point.x + 60, y: point.y - 14)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { tap in
                let nearest = coords.indices.min { hypot(coords[$0].x - tap.x, coords[$0].y - tap.y) < hypot(coords[$1].x - tap.x, coords[$1].y - tap.y) }
                guard let nearest, hypot(coords[nearest].x - tap.x, coords[nearest].y - tap.y) <= 48 else {
                    active = nil
                    return
                }
                active = active == nearest ? nil : nearest
            }
        }
        .frame(height: height)
        .enterProgress($progress, key: points.count, duration: 1.0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(points.map { "\(format(Double($0.x)))\(xUnit): \(format(Double($0.y)))\(yUnit)" }.joined(separator: ", "))
    }
}
