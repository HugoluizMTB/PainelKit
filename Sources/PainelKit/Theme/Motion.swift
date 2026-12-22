import SwiftUI

/// A chart's entrance, from 0 to 1. Reads as 1 straight away under Reduce Motion
/// or `painelStill`, so snapshots and reduced-motion users see the final state.
@MainActor
@propertyWrapper
public struct Entrance: DynamicProperty {
    @State private var raw: Double = 0
    @Environment(\.painelStill) private var still
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init() {}

    public var wrappedValue: Double { still || reduce ? 1 : raw }
    public var projectedValue: Binding<Double> { $raw }
}

/// Runs an entrance from 0 to 1 on appear and whenever `key` changes.
struct EnterProgress<Key: Equatable>: ViewModifier {
    let key: Key
    @Binding var progress: Double
    var duration: Double?
    @Themed private var theme
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.painelStill) private var still

    func body(content: Content) -> some View {
        content
            .onAppear(perform: run)
            .onChange(of: key) { _, _ in run() }
    }

    private func run() {
        guard !reduce, !still else { progress = 1; return }
        progress = 0
        withAnimation(theme.motion.enter(duration)) { progress = 1 }
    }
}

extension View {
    func enterProgress<Key: Equatable>(_ progress: Binding<Double>, key: Key, duration: Double? = nil) -> some View {
        modifier(EnterProgress(key: key, progress: progress, duration: duration))
    }

    /// Animates `value` changes with the theme's settle curve, unless motion is reduced.
    func settles<V: Equatable>(_ value: V) -> some View { modifier(Settle(value: value)) }
}

struct Settle<V: Equatable>: ViewModifier {
    let value: V
    @Themed private var theme
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.painelStill) private var still

    func body(content: Content) -> some View {
        content.animation(reduce || still ? nil : theme.motion.settle, value: value)
    }
}

/// Hands its content a value that eases to `target` on appear and on every
/// change (rings, meters, gauges). Shapes that animate their data interpolate
/// smoothly; under Reduce Motion or `painelStill` the target is used as is.
struct EasedReader<Content: View>: View {
    var target: Double
    var content: (Double) -> Content
    @State private var shown: Double
    @Themed private var theme
    @Environment(\.painelStill) private var still
    @Environment(\.accessibilityReduceMotion) private var reduce

    /// `start` is where the value rests before its first ease (0 for rings, the left end for a needle).
    init(target: Double, start: Double = 0, @ViewBuilder content: @escaping (Double) -> Content) {
        self.target = target
        self.content = content
        _shown = State(initialValue: start)
    }

    var body: some View {
        content(still || reduce ? target : shown)
            .onAppear { withAnimation(theme.motion.enter()) { shown = target } }
            .onChange(of: target) { _, new in withAnimation(theme.motion.settle) { shown = new } }
    }
}

/// Hover wash for rows and columns, eased with the quick curve.
struct HoverWash: ViewModifier {
    var radius: CGFloat
    var enabled: Bool = true
    @State private var over = false
    @Themed private var theme

    func body(content: Content) -> some View {
        content
            .background(over && enabled ? theme.colors.highlight : .clear,
                        in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .onHover { inside in withAnimation(theme.motion.quick) { over = inside } }
    }
}

extension View {
    func hoverWash(_ radius: CGFloat, enabled: Bool = true) -> some View {
        modifier(HoverWash(radius: radius, enabled: enabled))
    }
}

/// Grows `progress` with a stagger: item `index` starts a little after the one before.
func staggered(_ progress: Double, index: Int, step: Double = 0.05, cap: Double = 0.55) -> Double {
    let delay = min(cap, Double(index) * step)
    return min(1, max(0, (progress - delay) / (1 - delay)))
}

extension View {
    /// Turns an SF Symbol round and round while `active`. The rotate effect is
    /// macOS 15 and later; on macOS 14 the symbol stays still.
    @ViewBuilder
    func painelSpinning(_ active: Bool) -> some View {
        if #available(macOS 15, *) {
            symbolEffect(.rotate, options: .repeat(.continuous), isActive: active)
        } else {
            self
        }
    }
}
