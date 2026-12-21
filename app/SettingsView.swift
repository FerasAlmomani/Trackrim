import SwiftUI

/// The trackpad picture. Each edge has its own menu: pick which control lives there, or switch it off.
private struct TrackpadDiagram: View {
    @ObservedObject var prefs: Preferences

    private func picker(_ edge: Edge) -> some View {
        let current = prefs.layout[edge]
        let color = prefs.theme.color(edge)
        return Menu {
            Button { prefs.assign(nil, to: edge) } label: {
                Label("Off", systemImage: current == nil ? "checkmark" : "nosign")
            }
            Divider()
            ForEach(Control.allCases) { c in
                Button { prefs.assign(c, to: edge) } label: {
                    if current == c { Label(c.title, systemImage: "checkmark") } else { Text(c.title) }
                }
            }
        } label: {
            Text(current?.title ?? "Off")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(current == nil ? .gray : color)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.visible)
        .fixedSize()
        .help("\(edge.title) edge: choose what it controls")
    }

    private func bar(_ edge: Edge, horizontal: Bool) -> some View {
        let on = prefs.layout[edge] != nil
        let color = prefs.theme.color(edge)
        return Capsule()
            .fill(on ? color : Color.gray.opacity(0.35))
            .shadow(color: on ? color.opacity(0.8) : .clear, radius: 8)
            .frame(width: horizontal ? 150 : 8, height: horizontal ? 8 : 96)
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22)
                .fill(LinearGradient(colors: [Color(white: 0.20), Color(white: 0.11)], startPoint: .top, endPoint: .bottom))
            RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.14), lineWidth: 1)

            VStack(spacing: 4) {
                bar(.top, horizontal: true)
                picker(.top)
                Spacer()
                picker(.bottom)
                bar(.bottom, horizontal: true)
            }
            .padding(.vertical, 12)

            HStack(spacing: 0) {
                HStack(spacing: 8) { bar(.left, horizontal: false); picker(.left) }
                Spacer()
                HStack(spacing: 8) { picker(.right); bar(.right, horizontal: false) }
            }
            .padding(.horizontal, 16)
        }
        .frame(width: 400, height: 210)
    }
}

struct SettingsView: View {
    @ObservedObject var prefs = Preferences.shared
    let monitor: MultitouchMonitor
    let inputGuard: InputGuard
    @State private var trusted = InputGuard.isTrusted
    @State private var frames = 0
    @State private var touchActive = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Trackrim").font(.title2.weight(.semibold))
                    Text("Slide the edges of your trackpad").font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Toggle("", isOn: $prefs.enabled).toggleStyle(.switch).labelsHidden()
            }
            .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 10)

            TabView {
                Form {
                Section {
                    HStack { Spacer(); TrackpadDiagram(prefs: prefs); Spacer() }
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 4, trailing: 0))
                    HStack {
                        Text("Pick what each edge controls, or choose Off. Putting a control on an edge that is already used swaps the two.")
                            .font(.caption).foregroundColor(.secondary)
                        Spacer(minLength: 8)
                        Button("Reset") { prefs.layout = Edge.defaultLayout }
                            .controlSize(.small)
                    }
                } header: { Text("Edges") }

                }
                .formStyle(.grouped)
                .tabItem { Label("Edges", systemImage: "rectangle.dashed") }

                Form {
                Section("Gestures") {
                    Toggle("Tap an edge: mute (volume) or play/pause (seek)", isOn: $prefs.taps)
                    LabeledContent("Edge width") { Slider(value: $prefs.edgeWidth, in: 0.06...0.2).frame(width: 180) }
                    LabeledContent("Sensitivity") { Slider(value: $prefs.sensitivity, in: 0.6...2.5).frame(width: 180) }
                }

                Section("While you work") {
                    Toggle("Ignore edges while typing (palm guard)", isOn: $prefs.typingGuard)
                    Toggle("Keep the pointer still while sliding", isOn: $prefs.freeze)
                }

                }
                .formStyle(.grouped)
                .tabItem { Label("Gestures", systemImage: "hand.draw") }

                Form {
                Section("Appearance") {
                    HStack(spacing: 10) {
                        ForEach(Theme.allCases) { t in
                            Button { prefs.theme = t } label: {
                                VStack(spacing: 4) {
                                    HStack(spacing: 2) {
                                        ForEach([Edge.top, .left, .bottom, .right], id: \.self) { e in
                                            Circle().fill(t.color(e)).frame(width: 10, height: 10)
                                        }
                                    }
                                    .padding(8)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.15)))
                                    .overlay(RoundedRectangle(cornerRadius: 10)
                                        .stroke(prefs.theme == t ? Color.accentColor : Color.clear, lineWidth: 2))
                                    Text(t.name).font(.caption2)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    Toggle("Show on-screen indicator", isOn: $prefs.showHUD)
                }

                }
                .formStyle(.grouped)
                .tabItem { Label("Appearance", systemImage: "paintpalette") }

                Form {
                Section("General") {
                    Toggle("Open at login", isOn: $prefs.launchAtLogin)
                }

                Section("Status") {
                    LabeledContent("Trackpad", value: monitor.deviceCount > 0 ? "Detected" : "Not found")
                    LabeledContent("Touch input", value: touchActive ? "Receiving" : "Waiting for a touch")
                    LabeledContent("Keyboard light", value: KeyboardLight.isAvailable ? "Available" : "Not found")
                    LabeledContent("Accessibility") {
                        if trusted {
                            Text("Granted").foregroundColor(.secondary)
                        } else {
                            Button("Grant…") { InputGuard.requestTrust() }
                        }
                    }
                    if !trusted {
                        Text("Needed for seek, play/pause and keeping the pointer still. Volume, brightness and keyboard light work without it.")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                }
                .formStyle(.grouped)
                .tabItem { Label("General", systemImage: "gearshape") }
            }
        }
        .frame(width: 460, height: 560)
        .onReceive(timer) { _ in
            trusted = InputGuard.isTrusted
            let count = monitor.frameCount
            touchActive = count != frames
            frames = count
            inputGuard.ensureRunning()
        }
    }
}
