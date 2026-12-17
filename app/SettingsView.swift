import SwiftUI

struct SettingsView: View {
    @ObservedObject var prefs = Preferences.shared
    let monitor: MultitouchMonitor
    let inputGuard: InputGuard
    @State private var trusted = InputGuard.isTrusted
    @State private var frames = 0
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section("Edges") {
                Toggle("Right edge: volume", isOn: $prefs.volumeEdge)
                Toggle("Left edge: screen brightness", isOn: $prefs.brightnessEdge)
                Toggle("Bottom edge: keyboard light", isOn: $prefs.keyboardEdge)
                Toggle("Top edge: seek video", isOn: $prefs.seekEdge)
                Toggle("Tap an edge: mute (right) or play/pause (top)", isOn: $prefs.taps)
            }
            Section("Feel") {
                VStack(alignment: .leading) {
                    Text("Edge width")
                    Slider(value: $prefs.edgeWidth, in: 0.06...0.2)
                }
                VStack(alignment: .leading) {
                    Text("Sensitivity")
                    Slider(value: $prefs.sensitivity, in: 0.6...2.5)
                }
                Toggle("Keep the pointer still while sliding", isOn: $prefs.freeze)
                Toggle("Show on-screen indicator", isOn: $prefs.showHUD)
            }
            Section("General") {
                Toggle("Open at login", isOn: $prefs.launchAtLogin)
            }
            Section("Status") {
                LabeledContent("Trackpads found", value: "\(monitor.deviceCount)")
                LabeledContent("Touch frames received", value: "\(frames)")
                LabeledContent("Keyboard light", value: KeyboardLight.isAvailable ? "Available" : "Not found")
                HStack {
                    Text("Accessibility access")
                    Spacer()
                    if trusted {
                        Text("Granted").foregroundColor(.secondary)
                    } else {
                        Button("Grant…") { InputGuard.requestTrust() }
                    }
                }
                if !trusted {
                    Text("Needed for the keyboard seek keys, play/pause and for keeping the pointer still.")
                        .font(.caption).foregroundColor(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 600)
        .onReceive(timer) { _ in
            trusted = InputGuard.isTrusted
            frames = monitor.frameCount
            inputGuard.ensureRunning()
        }
    }
}
