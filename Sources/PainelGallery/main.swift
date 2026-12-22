import AppKit
import PainelKit
import SwiftUI

/// PainelGallery
///   (no flags)          opens a window with every widget, light by default
///   --dark              starts in dark
///   --snap <path.png>   renders the page offscreen to a PNG and exits (no window)
///   --section <name>    with --snap: only metrics, periods, controls, status or charts
///   --scale <n>         with --snap: pixel scale (default 2)
///   --width <pt>        with --snap: page width in points (default 1560)
///   --height <pt>       with --snap: clip the page to this height
let arguments = CommandLine.arguments

func value(after flag: String) -> String? {
    guard let i = arguments.firstIndex(of: flag), i + 1 < arguments.count else { return nil }
    return arguments[i + 1]
}

let startsDark = arguments.contains("--dark")

if let path = value(after: "--snap") {
    let sections = value(after: "--section").flatMap(GallerySection.init(rawValue:)).map { [$0] } ?? GallerySection.allCases
    let width = value(after: "--width").flatMap(Double.init).map { CGFloat($0) } ?? 1560
    let height = value(after: "--height").flatMap(Double.init).map { CGFloat($0) }
    let page = GalleryPage(dark: .constant(startsDark), sections: sections, snapshot: true)
        .frame(width: width)
        .frame(height: height, alignment: .top)
        .clipped()
        .background((startsDark ? PainelTheme.dark : .light).colors.background)
        .painelStill()
    let renderer = ImageRenderer(content: page)
    renderer.scale = value(after: "--scale").flatMap(Double.init).map { CGFloat($0) } ?? 2
    guard let image = renderer.cgImage else {
        FileHandle.standardError.write("could not render the gallery\n".data(using: .utf8)!)
        exit(1)
    }
    let rep = NSBitmapImageRep(cgImage: image)
    guard let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
    let url = URL(fileURLWithPath: path)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try png.write(to: url)
    print("\(path) \(image.width)x\(image.height)")
    exit(0)
}

struct GalleryWindow: View {
    @State private var dark = startsDark

    var body: some View {
        // Same adaptive page as the snapshots: it takes the window's width.
        ScrollView(.vertical) {
            GalleryPage(dark: $dark)
        }
        .background((dark ? PainelTheme.dark : .light).colors.background)
        .preferredColorScheme(dark ? .dark : .light)
    }
}

struct PainelGalleryApp: App {
    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        DispatchQueue.main.async { NSApplication.shared.activate(ignoringOtherApps: true) }
    }

    var body: some Scene {
        WindowGroup("PainelKit") {
            GalleryWindow().frame(minWidth: 640, minHeight: 520)
        }
        .defaultSize(width: 1440, height: 900)
        .windowResizability(.contentMinSize)
    }
}

PainelGalleryApp.main()
