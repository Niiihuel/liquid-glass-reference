import SwiftUI

extension UIImage {
    /// `rampx:-38,0` goes from black to white between two distances from the center, and `none` is empty. The level
    /// that a lens shows at a point says where the ray through that point comes from.
    static func ramp(_ name: String, bleed: Bool) -> UIImage {
        let size = bleed ? CGSize(width: 140, height: 100) : CGSize(width: 76, height: 54)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.preferredRange = .standard
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            let parts = name.split(separator: ":").map(String.init)
            guard parts.count == 2 else { return }
            let ends = parts[1].split(separator: ",").compactMap { Double($0) }
            let down = parts[0] == "rampy"
            let length = down ? size.height : size.width
            for i in 0..<Int(length * 3) {
                let from = Double(i) / 3
                let level = min(max((from + 1.0 / 6 - length / 2 - ends[0]) / (ends[1] - ends[0]), 0), 1)
                UIColor(red: level, green: level, blue: level, alpha: 1).setFill()
                context.fill(down ? CGRect(x: 0, y: from, width: size.width, height: 1.0 / 3)
                    : CGRect(x: from, y: 0, width: 1.0 / 3, height: size.height))
            }
        }.withRenderingMode(.alwaysOriginal)
        return bleed ? image.withAlignmentRectInsets(UIEdgeInsets(top: 35, left: 55, bottom: 35, right: 55)) : image
    }
}

/// What lies behind a component. Flat grays give the tone of the glass, steps its blur and its bend, and
/// `art` something like a real page. Positions are in points from the top left of the screen.
struct Backdrop: View {
    let name: String

    init(_ name: String) { self.name = name }

    var body: some View {
        Canvas { context, size in draw(&context, size) }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }

    private func draw(_ context: inout GraphicsContext, _ size: CGSize) {
        let parts = name.split(separator: ":", maxSplits: 1).map(String.init)
        let args = parts.count > 1 ? parts[1].split(separator: ",").map(String.init) : []
        func n(_ i: Int, _ fallback: Double) -> Double { args.indices.contains(i) ? Double(args[i]) ?? fallback : fallback }
        func fill(_ rect: CGRect, _ color: Color) { context.fill(Path(rect), with: .color(color)) }
        let all = CGRect(origin: .zero, size: size)
        switch parts[0] {
        case "rgb":
            fill(all, Color(hex: args[0]))
        case "stepy": // y, level above, level below
            fill(all, Color(level: n(2, 255)))
            fill(CGRect(x: 0, y: 0, width: size.width, height: n(0, 0)), Color(level: n(1, 0)))
        case "stepx": // x, level before, level after
            fill(all, Color(level: n(2, 255)))
            fill(CGRect(x: 0, y: 0, width: n(0, 0), height: size.height), Color(level: n(1, 0)))
        case "rampy": // y, level there, second y, level there. Blur leaves a ramp as it is, so it shows the bend alone.
            let pixel = 1.0 / 3
            for y in stride(from: 0, to: size.height, by: pixel) {
                let t = min(max((y + pixel / 2 - n(0, 0)) / (n(2, 874) - n(0, 0)), 0), 1)
                fill(CGRect(x: 0, y: y, width: size.width, height: pixel), Color(level: n(1, 0) + (n(3, 255) - n(1, 0)) * t))
            }
        case "rampx":
            let pixel = 1.0 / 3
            for x in stride(from: 0, to: size.width, by: pixel) {
                let t = min(max((x + pixel / 2 - n(0, 0)) / (n(2, 402) - n(0, 0)), 0), 1)
                fill(CGRect(x: x, y: 0, width: pixel, height: size.height), Color(level: n(1, 0) + (n(3, 255) - n(1, 0)) * t))
            }
        case "lines": // period, thickness, line level, ground level
            fill(all, Color(level: n(3, 255)))
            for y in stride(from: 0, to: size.height, by: n(0, 8)) {
                fill(CGRect(x: 0, y: y, width: size.width, height: n(1, 1)), Color(level: n(2, 0)))
            }
        case "grid": // cell, first level, second level
            let cell = n(0, 8)
            fill(all, Color(level: n(1, 200)))
            for row in 0...Int(size.height / cell) {
                for column in 0...Int(size.width / cell) where (row + column) % 2 == 0 {
                    fill(CGRect(x: Double(column) * cell, y: Double(row) * cell, width: cell, height: cell), Color(level: n(2, 255)))
                }
            }
        case "art":
            fill(all, Color(level: n(1, 236)))
            Self.art(&context, size, bottom: n(0, 809))
        default:
            fill(all, Color(level: n(0, 255)))
        }
    }

    /// Three covers that end at `bottom`, with lines of text under them: hard edges, vivid color, busy detail.
    private static func art(_ context: inout GraphicsContext, _ size: CGSize, bottom: Double) {
        func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect { CGRect(x: x, y: y, width: w, height: h) }
        let top = bottom - 162
        let covers = [rect(-46, top, 162, 162), rect(129, top, 162, 162), rect(302, top, 162, 162)]
        context.fill(Path(covers[0]), with: .linearGradient(
            Gradient(colors: [Color(hex: "C0909C"), Color(hex: "F98545"), Color(hex: "7A3A3E")]),
            startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom)))
        for (x, y, w, h) in [(37.0, 20.0, 11.0, 100.0), (8.0, 58.0, 26.0, 60.0), (66.0, 62.0, 6.0, 70.0)] {
            context.fill(Path(rect(x, top + y, w, h)), with: .color(Color(hex: "5B3436")))
        }
        context.fill(Path(covers[1]), with: .color(Color(hex: "F6D100")))
        for i in 0..<5 {
            let x = 140 + Double(i) * 29
            context.fill(Path(ellipseIn: rect(x, top + 60, 27, 60)), with: .color(.black))
            context.fill(Path(ellipseIn: rect(x + 4, top + 64, 19, 52)), with: .color(Color(hex: i % 2 == 0 ? "FF5C9A" : "1FB6D9")))
        }
        context.fill(Path(rect(138, top + 128, 144, 6)), with: .color(.black))
        context.fill(Path(covers[2]), with: .color(Color(hex: "FBB400")))
        for (x, y, r) in [(330.0, 40.0, 34.0), (372.0, 84.0, 30.0), (340.0, 124.0, 18.0), (392.0, 134.0, 16.0)] {
            context.fill(Path(ellipseIn: rect(x - r, top + y - r, 2 * r, 2 * r)), with: .color(Color(hex: "FF2F5E")))
        }
        for y in stride(from: 24.0, to: top, by: 26) {
            context.draw(Text("Sample text behind the glass, line after line").font(.system(size: 15)).foregroundStyle(Color(level: 90)),
                         at: CGPoint(x: 20, y: y), anchor: .topLeading)
        }
        for (x, title) in [(-40.0, "Music Charts"), (129.0, "Nuevo Pop"), (302.0, "Breaking Pop")] {
            context.draw(Text(title).font(.system(size: 13)).foregroundStyle(Color(level: 40)),
                         at: CGPoint(x: x, y: bottom + 8), anchor: .topLeading)
            context.draw(Text("Updated weekly").font(.system(size: 13)).foregroundStyle(Color(level: 140)),
                         at: CGPoint(x: x, y: bottom + 26), anchor: .topLeading)
        }
    }
}
