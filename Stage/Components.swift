import SwiftUI

/// The stock components that need a page around them, one at a time: `kind` says which.
struct ComponentScene: View {
    let spec: Spec
    @State private var shown = true
    @State private var text = "Text"
    @State private var secret = "secret"
    @State private var query = ""
    @State private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    @State private var color = Color.orange
    @State private var choice = 1
    @State private var on = true
    @State private var page = 1

    var body: some View {
        switch spec["kind"] ?? "" {
        case "toolbar": toolbar
        case "search": NavigationStack { Backdrop(spec.background).navigationTitle("Search").searchable(text: $query) }
        case "push": push
        case "form": form
        case "alert": Backdrop(spec.background).alert("Delete this item?", isPresented: $shown) {
            Button("Delete", role: .destructive) {}
            Button("Cancel", role: .cancel) {}
        } message: { Text("It will be gone from all your devices.") }
        case "prompt": Backdrop(spec.background).alert("New folder", isPresented: $shown) {
            TextField("Name", text: $text)
            Button("Cancel", role: .cancel) {}
            Button("Create") {}
        }
        case "dialog": ZStack {
            Backdrop(spec.background)
            Button("Options") {}.buttonStyle(.glass)
                .confirmationDialog("Options", isPresented: $shown, titleVisibility: .visible) {
                    Button("Duplicate") {}
                    Button("Share") {}
                    Button("Delete", role: .destructive) {}
                }
        }
        case "sheet": Backdrop(spec.background).sheet(isPresented: $shown) { sheet }
        case "popover": ZStack {
            Backdrop(spec.background)
            Button("Info", systemImage: "info") {}.labelStyle(.iconOnly).buttonStyle(.glass)
                .popover(isPresented: $shown) {
                    Text("A popover with a line of text").padding().presentationCompactAdaptation(.popover)
                }
        }
        case "menu": menus
        case "buttons": buttons
        case "fields": fields
        case "pickers": pickers
        case "wheel": ZStack {
            Backdrop(spec.background)
            Picker("Hour", selection: $choice) { ForEach(0..<24, id: \.self) { Text("\($0)") } }.pickerStyle(.wheel)
        }
        case "calendar": ZStack {
            Backdrop(spec.background)
            DatePicker("Date", selection: $date).datePickerStyle(.graphical).padding().glassEffect(in: .rect(cornerRadius: 26)).padding()
        }
        case "progress": progress
        case "pages": TabView(selection: $page) {
            ForEach(0..<5, id: \.self) { _ in Backdrop(spec.background) }
        }
        .tabViewStyle(.page).indexViewStyle(.page(backgroundDisplayMode: .always)).ignoresSafeArea()
        case "empty": ContentUnavailableView("No Results", systemImage: "magnifyingglass", description: Text("Check the spelling."))
        default: Backdrop(spec.background)
        }
    }

    private var toolbar: some View {
        NavigationStack {
            Backdrop(spec.background)
                .navigationTitle("Title")
                .navigationSubtitle("Subtitle")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { Button(role: .close) {} }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button("Share", systemImage: "square.and.arrow.up") {}
                        Button("More", systemImage: "ellipsis") {}
                    }
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                    ToolbarItem(placement: .topBarTrailing) { Button(role: .confirm) {} }
                    ToolbarItemGroup(placement: .bottomBar) {
                        Button("Undo", systemImage: "arrow.uturn.backward") {}
                        Button("Redo", systemImage: "arrow.uturn.forward") {}
                    }
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) { Button("Edit") {} }
                }
        }
    }

    private var push: some View {
        NavigationStack {
            ZStack {
                Backdrop(spec.background)
                NavigationLink("Open") { Backdrop("art").navigationTitle("Detail") }.buttonStyle(.glass)
            }
            .navigationTitle("List")
            .toolbar { Button("Add", systemImage: "plus") {} }
        }
    }

    private var form: some View {
        NavigationStack {
            Form {
                Section("Section") {
                    Toggle("Notifications", isOn: $on)
                    Picker("Choice", selection: $choice) { ForEach(0..<3, id: \.self) { Text("Option \($0)") } }
                    NavigationLink("Detail") { Text("Detail") }
                    LabeledContent("Version", value: "1.0")
                }
                Section {
                    TextField("Name", text: $text)
                    Button("Sign Out", role: .destructive) {}
                } footer: { Text("A footer says what the section is for.") }
                Section("Chosen") {
                    Label("Selected", systemImage: "checkmark")
                    Label("Plain", systemImage: "folder")
                }
            }
            .navigationTitle("Settings")
        }
    }

    private var sheet: some View {
        NavigationStack {
            List { ForEach(0..<12, id: \.self) { Text("Row \($0)") } }
                .navigationTitle("Sheet")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(role: .close) {} }
                    ToolbarItem(placement: .confirmationAction) { Button(role: .confirm) {} }
                }
        }
        .presentationDetents(spec.flag("large") ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
    }

    /// Menus only open by touch: `do=tap:60,200` and `do=press:201,480,1`.
    private var menus: some View {
        ZStack {
            Backdrop(spec.background)
            Menu("More", systemImage: "ellipsis") {
                Section("Edit") {
                    Button("Copy", systemImage: "doc.on.doc") {}
                    Button("Paste", systemImage: "doc.on.clipboard") {}.disabled(true)
                }
                Toggle("Show Hidden", isOn: $on)
                Menu("Sort By", systemImage: "arrow.up.arrow.down") { Button("Name") {}; Button("Date") {} }
                Button("Delete", systemImage: "trash", role: .destructive) {}
            }
            .labelStyle(.iconOnly).buttonStyle(.glass).buttonBorderShape(.circle).controlSize(.large)
            .position(x: 60, y: 200)
            RoundedRectangle(cornerRadius: 24).fill(.teal).frame(width: 180, height: 120)
                .contextMenu {
                    Button("Share", systemImage: "square.and.arrow.up") {}
                    Button("Favorite", systemImage: "star") {}
                    Button("Delete", systemImage: "trash", role: .destructive) {}
                }
                .position(x: 201, y: 480)
        }
        .ignoresSafeArea()
    }

    /// Every style and size, at rest, prominent, tinted and disabled.
    private var buttons: some View {
        ZStack {
            Backdrop(spec.background)
            VStack(spacing: 18) {
                ForEach([ControlSize.mini, .small, .regular, .large, .extraLarge], id: \.self) { size in
                    HStack(spacing: 12) {
                        Button("Glass") {}.buttonStyle(.glass)
                        Button("Strong") {}.buttonStyle(.glassProminent)
                        Button("Add", systemImage: "plus") {}.labelStyle(.iconOnly).buttonStyle(.glass).buttonBorderShape(.circle)
                        Button("Off") {}.buttonStyle(.glass).disabled(true)
                    }
                    .controlSize(size)
                }
                HStack(spacing: 12) {
                    Button("Bordered") {}.buttonStyle(.bordered)
                    Button("Filled") {}.buttonStyle(.borderedProminent)
                    Button("Plain") {}.buttonStyle(.borderless)
                }
                HStack(spacing: 12) {
                    Button("Tint") {}.buttonStyle(.glass(.regular.tint(.orange)))
                    Button("Clear") {}.buttonStyle(.glass(.clear))
                    Button("Delete", role: .destructive) {}.buttonStyle(.glass)
                }
                GlassEffectContainer(spacing: 16) {
                    HStack(spacing: 10) {
                        ForEach(["pencil", "eraser", "lasso"], id: \.self) {
                            Image(systemName: $0).frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
                        }
                    }
                }
            }
        }
    }

    private var fields: some View {
        ZStack {
            Backdrop(spec.background)
            VStack(spacing: 24) {
                TextField("Empty", text: .constant(""))
                TextField("Name", text: $text)
                SecureField("Password", text: $secret)
                TextField("Glass", text: $text).textFieldStyle(.plain).padding(.horizontal, 16).frame(height: 48).glassEffect()
            }
            .textFieldStyle(.roundedBorder).padding(.horizontal, 24)
        }
    }

    private var pickers: some View {
        ZStack {
            Backdrop(spec.background)
            VStack(spacing: 24) {
                Picker("Menu", selection: $choice) { ForEach(0..<3, id: \.self) { Text("Option \($0)") } }.pickerStyle(.menu)
                Picker("Segments", selection: $choice) {
                    ForEach(0..<4, id: \.self) { Text(["One", "Two", "Three", "Four"][$0]) }
                }
                .pickerStyle(.segmented)
                DatePicker("Date", selection: $date)
                ColorPicker("Color", selection: $color)
                Slider(value: .constant(0.4), in: 0...1, step: 0.1) { Text("Steps") }
                Slider(value: .constant(0.7)) { Text("Sound") } minimumValueLabel: { Image(systemName: "speaker") } maximumValueLabel: {
                    Image(systemName: "speaker.wave.3")
                }
            }
            .padding(.horizontal, 24)
        }
    }

    private var progress: some View {
        ZStack {
            Backdrop(spec.background)
            VStack(spacing: 30) {
                ProgressView()
                ProgressView().controlSize(.large)
                ProgressView(value: 0.4) { Text("Loading") } currentValueLabel: { Text("40 %") }
                Gauge(value: 0.6) { Text("Speed") }
                Gauge(value: 0.6) { Text("km") } currentValueLabel: { Text("60") }.gaugeStyle(.accessoryCircular)
                Label("Label", systemImage: "star.fill")
            }
            .padding(.horizontal, 24)
        }
    }
}
