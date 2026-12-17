import AppKit
import SwiftUI

/// Colour themes. Each theme colours the four edges, the settings picture and the on-screen indicator.
enum Theme: String, CaseIterable, Identifiable {
    case classic, vivid, sunset, ocean, forest, graphite

    var id: String { rawValue }

    var name: String {
        switch self {
        case .classic: return "Classic"
        case .vivid: return "Vivid"
        case .sunset: return "Sunset"
        case .ocean: return "Ocean"
        case .forest: return "Forest"
        case .graphite: return "Graphite"
        }
    }

    /// Colours in the order: right (volume), left (brightness), bottom (keyboard light), top (seek).
    private var rgb: [(Double, Double, Double)] {
        switch self {
        case .classic: return [(0.16, 0.59, 1.00), (0.39, 0.82, 1.00), (0.04, 0.39, 0.85), (0.50, 0.72, 1.00)]
        case .vivid: return [(0.20, 0.78, 0.35), (1.00, 0.58, 0.00), (1.00, 0.22, 0.37), (0.37, 0.36, 0.90)]
        case .sunset: return [(1.00, 0.55, 0.30), (1.00, 0.78, 0.35), (0.95, 0.35, 0.50), (0.80, 0.45, 0.95)]
        case .ocean: return [(0.20, 0.75, 1.00), (0.45, 0.90, 0.95), (0.30, 0.50, 1.00), (0.55, 0.65, 1.00)]
        case .forest: return [(0.40, 0.90, 0.50), (0.85, 0.90, 0.40), (0.30, 0.75, 0.55), (0.60, 0.85, 0.65)]
        case .graphite: return [(0.90, 0.90, 0.92), (0.78, 0.78, 0.80), (0.68, 0.68, 0.70), (0.82, 0.82, 0.84)]
        }
    }

    func nsColor(_ edge: Edge) -> NSColor {
        let index: Int
        switch edge {
        case .right: index = 0
        case .left: index = 1
        case .bottom: index = 2
        case .top: index = 3
        }
        let c = rgb[index]
        return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)
    }

    func color(_ edge: Edge) -> Color { Color(nsColor(edge)) }

    static var current: Theme { Theme(rawValue: UserDefaults.standard.string(forKey: "theme") ?? "") ?? .classic }
}
