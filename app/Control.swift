import Foundation

/// What an edge can do. Any control can be put on any edge.
enum Control: String, CaseIterable, Identifiable {
    case volume, brightness, keyboardLight, seek

    var id: String { rawValue }

    var title: String {
        switch self {
        case .volume: return "Volume"
        case .brightness: return "Brightness"
        case .keyboardLight: return "Keyboard light"
        case .seek: return "Seek video"
        }
    }

    /// What a quick tap on the edge does, if anything.
    var tapDetail: String? {
        switch self {
        case .volume: return "mute / unmute"
        case .seek: return "play / pause"
        case .brightness, .keyboardLight: return nil
        }
    }
}

extension Edge {
    var title: String {
        switch self {
        case .top: return "Top"
        case .left: return "Left"
        case .right: return "Right"
        case .bottom: return "Bottom"
        }
    }

    /// The layout that ships by default.
    static let defaultLayout: [Edge: Control] = [.right: .volume, .left: .brightness, .bottom: .keyboardLight, .top: .seek]
}

/// Pure assignment rules, kept free of UserDefaults so they can be tested.
enum EdgeLayout {
    /// Puts `control` on `edge` (or clears the edge when nil).
    /// A control lives on one edge only: if it was somewhere else, the control that
    /// used to be on `edge` moves there, so nothing is lost by accident.
    static func assign(_ control: Control?, to edge: Edge, in layout: [Edge: Control]) -> [Edge: Control] {
        var result = layout
        guard let control else { result[edge] = nil; return result }
        let displaced = result[edge]
        let previousEdge = result.first(where: { $0.value == control })?.key
        result[edge] = control
        if let previousEdge, previousEdge != edge {
            result[previousEdge] = displaced
        }
        return result
    }

    static func encode(_ layout: [Edge: Control]) -> [String: String] {
        Dictionary(uniqueKeysWithValues: layout.map { ($0.key.rawValue, $0.value.rawValue) })
    }

    static func decode(_ raw: [String: String]) -> [Edge: Control] {
        var result: [Edge: Control] = [:]
        var used = Set<Control>()
        for edge in Edge.allCases {
            if let name = raw[edge.rawValue], let c = Control(rawValue: name), !used.contains(c) {
                result[edge] = c
                used.insert(c)
            }
        }
        return result
    }
}
