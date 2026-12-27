import SwiftUI

struct SceneView: View {
    let spec: Spec

    var body: some View {
        switch spec["scene"] ?? "empty" {
        case "tabbar": TabBarScene(spec: spec)
        case "controls": ControlsScene(spec: spec)
        case "glass": GlassScene(spec: spec)
        case "component": ComponentScene(spec: spec)
        case "player": PlayerScene(spec: spec)
        case "nowplaying": NowPlayingScene(spec: spec)
        default: Backdrop(spec.background)
        }
    }
}

/// `tabs` (1 to 5), `selected`, `search` (a search tab apart), `accessory`, `scroll`, `minimize`, and `icon`: a ramp
/// on the middle tab and nothing on the others (see `UIImage.ramp`), `bleed` to draw it past its place.
struct TabBarScene: View {
    let spec: Spec
    @State private var selection: Int

    private static let items = [
        ("Home", "house.fill"), ("New", "square.grid.2x2.fill"), ("Radio", "dot.radiowaves.left.and.right"),
        ("Library", "music.note.square.stack.fill"), ("Search", "magnifyingglass"),
    ]

    init(spec: Spec) {
        self.spec = spec
        _selection = State(initialValue: Int(spec.number("selected", 1)))
    }

    var body: some View {
        TabView(selection: $selection) {
            ForEach(0..<Int(spec.number("tabs", 5)), id: \.self) { i in
                Tab(value: i) { page } label: {
                    if let icon = spec["icon"] {
                        Image(uiImage: .ramp(i == 2 ? icon : "none", bleed: spec.flag("bleed")))
                    } else {
                        Label(Self.items[i].0, systemImage: Self.items[i].1)
                    }
                }
            }
            if spec.flag("search") {
                Tab(value: 9, role: .search) { page }
            }
        }
        .tabBarMinimizeBehavior(spec.flag("minimize") ? .onScrollDown : .automatic)
        .tabViewBottomAccessory(isEnabled: spec.flag("accessory")) {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 7).fill(.indigo).frame(width: 30, height: 30)
                Text("Now Playing").font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: "play.fill")
                Image(systemName: "forward.fill")
            }
            .padding(.horizontal, 16)
        }
    }

    @ViewBuilder private var page: some View {
        if spec.flag("scroll") {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(0..<24, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color(hue: Double(i % 8) / 8, saturation: 0.7, brightness: 0.95))
                            .frame(height: 120)
                    }
                }
                .padding()
            }
        } else {
            Backdrop(spec.background)
        }
    }
}

/// Bare glass: a circle, a capsule, a card and a bar, `clear` or regular. With `press`, glass that answers to a finger,
/// from narrow to wide and from low to tall: how much of its size a press adds.
struct GlassScene: View {
    let spec: Spec

    var body: some View {
        ZStack {
            Backdrop(spec.background)
            if spec.flag("press") {
                piece(Capsule(), 201, 100, 360, 50)
                piece(Capsule(), 110, 180, 180, 50)
                piece(Capsule(), 301, 180, 160, 34)
                piece(RoundedRectangle(cornerRadius: 26), 110, 320, 180, 160)
                piece(RoundedRectangle(cornerRadius: 26), 301, 280, 160, 80)
                piece(Circle(), 250, 370, 36, 36)
                piece(Circle(), 330, 380, 80, 80)
                piece(RoundedRectangle(cornerRadius: 34), 201, 560, 360, 220)
            } else {
                piece(Circle(), 60, 120, 44, 44)
                piece(Capsule(), 240, 120, 160, 44)
                piece(RoundedRectangle(cornerRadius: 34), 201, 300, 320, 160)
                piece(Capsule(), 201, 822, 360, 62)
            }
        }
        .ignoresSafeArea()
    }

    private func piece(_ shape: some Shape, _ x: Double, _ y: Double, _ width: Double, _ height: Double) -> some View {
        Text(spec.flag("press") ? "A" : "")
            .frame(width: width, height: height)
            .contentShape(shape)
            .glassEffect((spec.flag("clear") ? Glass.clear : .regular).interactive(spec.flag("press")), in: shape)
            .position(x: x, y: y)
    }
}

/// The small controls together, to see at once how each one looks.
struct ControlsScene: View {
    let spec: Spec
    @State private var on = true
    @State private var off = false
    @State private var value = 0.5
    @State private var count = 1
    @State private var segment = 0

    var body: some View {
        ZStack {
            Backdrop(spec.background)
            VStack(spacing: 30) {
                HStack(spacing: 24) {
                    Toggle("On", isOn: $on).labelsHidden()
                    Toggle("Off", isOn: $off).labelsHidden()
                    Stepper("Count", value: $count).labelsHidden()
                }
                Slider(value: $value) { Text("Value") }
                Picker("Range", selection: $segment) {
                    ForEach(0..<3, id: \.self) { Text(["Day", "Week", "Month"][$0]) }
                }
                .pickerStyle(.segmented)
                HStack(spacing: 16) {
                    Button("Glass") {}.buttonStyle(.glass)
                    Button("Prominent") {}.buttonStyle(.glassProminent)
                    Button("Share", systemImage: "square.and.arrow.up") {}
                        .labelStyle(.iconOnly).buttonStyle(.glass).buttonBorderShape(.circle)
                }
                .controlSize(.large)
                HStack(spacing: 16) {
                    Button("Bordered") {}.buttonStyle(.bordered)
                    Button("Filled") {}.buttonStyle(.borderedProminent)
                }
                ProgressView(value: 0.4)
                HStack(spacing: 16) {
                    Text("Regular").padding().glassEffect()
                    Text("Clear").padding().glassEffect(.clear)
                    Text("Tinted").padding().glassEffect(.regular.tint(.orange))
                }
            }
            .padding(.horizontal, 24)
        }
    }
}
