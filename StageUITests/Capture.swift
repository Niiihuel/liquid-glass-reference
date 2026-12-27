import XCTest

/// Walks through `/tmp/stage/plan.txt`: what `capture.sh` cannot do alone. Each line is a scene (see
/// `Stage/StageApp.swift`) with a `name`. `tree` saves the frames of its elements, and `do` is a gesture:
/// `tap:x,y`, `press:x,y,seconds` or `drag:x1,y1,x2,y2,seconds before,points a second,seconds after`, in points of
/// the screen, or several joined by `+`. Others: `wait:seconds`, `touch:label` taps an element by its label or
/// identifier, `snap:suffix` keeps a picture and the elements of the application and of the system, `turn:left` or
/// `turn:up` rotates, `lock:`, `wake:` and `home:` press the buttons (locking has no public API), and `back:` returns.
/// `fresh` starts the application again, for what a scene before may have left open.
/// While a gesture lasts, `burst.txt` holds its name: `capture.sh` takes pictures from outside meanwhile. That slows
/// the simulator down, so `quiet` leaves the gesture to the video.
@MainActor
final class Capture: XCTestCase {
    private let folder = "/tmp/stage"

    func testPlan() throws {
        continueAfterFailure = true
        let plan = try String(contentsOfFile: folder + "/plan.txt", encoding: .utf8)
        let app = XCUIApplication()
        app.launch()
        for line in plan.split(whereSeparator: \.isNewline).map(String.init) where !line.hasPrefix("#") {
            var values: [String: String] = [:]
            for pair in line.split(separator: ";") {
                let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
                values[parts[0]] = parts.count == 2 ? parts[1] : "1"
            }
            guard let name = values["name"] else { continue }
            if values["fresh"] != nil {
                app.terminate()
                try? FileManager.default.removeItem(atPath: folder + "/ready.txt")
                try line.write(toFile: folder + "/scene.txt", atomically: true, encoding: .utf8)
                app.launch()
            }
            try show(line)
            if let gesture = values["do"] {
                if values["quiet"] == nil { try name.write(toFile: folder + "/burst.txt", atomically: true, encoding: .utf8) }
                for step in gesture.split(separator: "+") { perform(String(step), of: name, in: app) }
                try? FileManager.default.removeItem(atPath: folder + "/burst.txt")
                Thread.sleep(forTimeInterval: values["after"].flatMap(Double.init) ?? 0.8)
                try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(folder)/shots/\(name).png"))
            }
            if values["tree"] != nil {
                try app.debugDescription.write(toFile: "\(folder)/shots/\(name).txt", atomically: true, encoding: .utf8)
            }
        }
    }

    private func show(_ scene: String) throws {
        try scene.write(toFile: folder + "/scene.txt", atomically: true, encoding: .utf8)
        let end = Date().addingTimeInterval(60)
        while (try? String(contentsOfFile: folder + "/ready.txt", encoding: .utf8)) != scene {
            guard Date() < end else { return XCTFail("the app never showed \(scene)") }
            Thread.sleep(forTimeInterval: 0.03)
        }
    }

    private func perform(_ gesture: String, of name: String, in app: XCUIApplication) {
        let parts = gesture.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        switch parts[0] {
        case "wait": return Thread.sleep(forTimeInterval: Double(parts[1])!)
        case "home": return XCUIDevice.shared.press(.home)
        case "back": return app.activate()
        case "turn": return XCUIDevice.shared.orientation = parts[1] == "left" ? .landscapeLeft : .portrait
        case "lock", "wake":
            let press = NSSelectorFromString("pressLockButton")
            guard XCUIDevice.shared.responds(to: press) else { return XCTFail("no lock button") }
            XCUIDevice.shared.perform(press)
            return
        case "snap":
            let path = "\(folder)/shots/\(name)-\(parts[1])"
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: path + ".png"))
            let elements = app.state == .runningForeground ? app.debugDescription : ""
            try? (elements + "\n=== SYSTEM ===\n" + system.debugDescription).write(toFile: path + ".txt", atomically: true, encoding: .utf8)
            return
        case "touch":
            let named = NSPredicate(format: "label CONTAINS[c] %@ OR identifier CONTAINS[c] %@", parts[1], parts[1])
            for owner in [app, system] where owner.state == .runningForeground || owner == system {
                let found = owner.descendants(matching: .any).matching(named).allElementsBoundByIndex.last { $0.isHittable }
                if let found { return found.tap() }
            }
            return XCTFail("\(name): nothing is called \(parts[1])")
        default: break
        }
        let n = parts[1].split(separator: ",").compactMap { Double($0) }
        let origin = app.coordinate(withNormalizedOffset: .zero)
        func point(_ i: Int) -> XCUICoordinate { origin.withOffset(CGVector(dx: n[i], dy: n[i + 1])) }
        switch parts[0] {
        case "tap": point(0).tap()
        case "press": point(0).press(forDuration: n[2])
        case "drag":
            point(0).press(forDuration: n[4], thenDragTo: point(2), withVelocity: XCUIGestureVelocity(rawValue: n[5]),
                           thenHoldForDuration: n[6])
        default: XCTFail("unknown gesture \(gesture)")
        }
    }
}
