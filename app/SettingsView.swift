import SwiftUI

/// Clickable trackpad picture: each glowing edge turns that gesture on or off.
private struct TrackpadDiagram: View {
    @ObservedObject var prefs: Preferences

    private func edge(_ on: Binding<Bool>, _ color: Color, _ title: String, _ detail: String, horizontal: Bool) -> some View {
        Button { on.wrappedValue.toggle() } label: {
            ZStack {
                Capsule()
                    .fill(on.wrappedValue ? color : Color.gray.opacity(0.35))
                    .shadow(color: on.wrappedValue ? color.opacity(0.8) : .clear, radius: 8)
                    .frame(width: horizontal ? 150 : 8, height: horizontal ? 8 : 100)
            }
            .frame(width: horizontal ? 190 : 34, height: horizontal ? 30 : 130)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(title): \(detail)")
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22)
                .fill(LinearGradient(colors: [Color(white: 0.20), Color(white: 0.11)], startPoint: .top, endPoint: .bottom))
            RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.14), lineWidth: 1)

            VStack(spacing: 0) {
                edge($prefs.seekEdge, prefs.theme.color(.top), "Top edge", "seek video", horizontal: true)
                Spacer()
                edge($prefs.keyboardEdge, prefs.theme.color(.bottom), "Bottom edge", "keyboard light", horizontal: true)
            }
            .padding(.vertical, 6)
            HStack(spacing: 0) {
                edge($prefs.brightnessEdge, prefs.theme.color(.left), "Left edge", "screen brightness", horizontal: false)
                Spacer()
                edge($prefs.volumeEdge, prefs.theme.color(.right), "Right edge", "volume", horizontal: false)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 6) {
                label("Seek video", prefs.seekEdge, prefs.theme.color(.top))
                HStack {
                    label("Brightness", prefs.brightnessEdge, prefs.theme.color(.left))
                    Spacer()
                    label("Volume", prefs.volumeEdge, prefs.theme.color(.right))
                }
                label("Keyboard light", prefs.keyboardEdge, prefs.theme.color(.bottom))
            }
            .padding(.horizontal, 44)
        }
        .frame(width: 360, height: 190)
    }

    private func label(_ text: String, _ on: Bool, _ color: Color) -> some View {
        Text(text).font(.system(size: 11, weight: .medium))
            .foregroundColor(on ? color : .gray)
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
            .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 12)

            TrackpadDiagram(prefs: prefs)
                .padding(.bottom, 4)
            Text("Click an edge to turn it on or off")
                .font(.caption).foregroundColor(.secondary).padding(.bottom, 4)

            Form {
                Section("Theme") {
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
                }
                Section("Feel") {
                    Toggle("Tap an edge: mute (right) or play/pause (top)", isOn: $prefs.taps)
                    LabeledContent("Edge width") { Slider(value: $prefs.edgeWidth, in: 0.06...0.2).frame(width: 180) }
                    LabeledContent("Sensitivity") { Slider(value: $prefs.sensitivity, in: 0.6...2.5).frame(width: 180) }
                    Toggle("Ignore edges while typing (palm guard)", isOn: $prefs.typingGuard)
                    Toggle("Keep the pointer still while sliding", isOn: $prefs.freeze)
                    Toggle("Show on-screen indicator", isOn: $prefs.showHUD)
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
        }
        .frame(width: 440, height: 760)
        .onReceive(timer) { _ in
            trusted = InputGuard.isTrusted
            let count = monitor.frameCount
            touchActive = count != frames
            frames = count
            inputGuard.ensureRunning()
        }
    }
}
