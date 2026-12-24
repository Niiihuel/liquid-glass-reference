import SwiftUI

/// Shows one stock component over a known background, as `/tmp/stage/scene.txt` says.
/// The simulator shares the file system of its Mac, so the driver writes that file from outside.
@main
struct StageApp: App {
    @StateObject private var stage = StageModel()

    var body: some Scene {
        WindowGroup {
            SceneView(spec: stage.spec)
                .id(stage.spec.raw)
                .preferredColorScheme(stage.spec.dark ? .dark : .light)
                .tint(stage.spec.tint)
                .statusBarHidden()
        }
    }
}

@MainActor
final class StageModel: ObservableObject {
    static let folder = "/tmp/stage"
    @Published private(set) var spec = Spec(raw: "scene=empty")
    private var timer: Timer?

    init() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
    }

    /// Takes a new scene, and says so in `ready.txt` once it had time to settle.
    private func poll() {
        guard let raw = try? String(contentsOfFile: Self.folder + "/scene.txt", encoding: .utf8), raw != spec.raw
        else { return }
        spec = Spec(raw: raw)
        DispatchQueue.main.asyncAfter(deadline: .now() + spec.number("settle", 0.8)) {
            try? raw.write(toFile: Self.folder + "/ready.txt", atomically: true, encoding: .utf8)
        }
    }
}

/// `key=value` pairs separated by `;`.
struct Spec: Equatable {
    let raw: String
    private let values: [String: String]

    init(raw: String) {
        self.raw = raw
        var values: [String: String] = [:]
        for pair in raw.split(whereSeparator: { $0 == ";" || $0.isNewline }) {
            let parts = pair.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            values[parts[0]] = parts.count == 2 ? parts[1] : "1"
        }
        self.values = values
    }

    subscript(key: String) -> String? { values[key] }
    func flag(_ key: String) -> Bool { values[key].map { $0 != "0" } ?? false }
    func number(_ key: String, _ fallback: Double) -> Double { values[key].flatMap(Double.init) ?? fallback }

    var dark: Bool { flag("dark") }
    var background: String { values["bg"] ?? "gray:255" }
    var tint: Color? { values["tint"].map { Color(hex: $0) } }
}

extension Color {
    init(hex: String) {
        let v = UInt32(hex, radix: 16) ?? 0
        self.init(.sRGB, red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
    }

    init(level: Double) { self.init(.sRGB, white: level / 255) }
}
