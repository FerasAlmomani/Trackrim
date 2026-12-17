import Foundation

enum Edge: String, CaseIterable {
    case left, right, top, bottom
}

struct TouchPoint {
    var id: Int32
    var x: Double   // 0...1, left to right
    var y: Double   // 0...1, bottom to top
    var state: Int32
}

struct EngineConfig {
    var edgeWidth: Double = 0.12
    var enabledEdges: Set<Edge> = Set(Edge.allCases)
    var tapsEnabled: Bool = true
    /// Ignore edge gestures while the user is typing, so a resting palm never triggers them.
    var typingGuard: Bool = true
}

enum GestureEvent: Equatable {
    case began(Edge)
    case slid(Edge, Double)   // signed delta along the edge, in "edge lengths"
    case tapped(Edge)
    case ended(Edge, moved: Bool)
}

/// Turns raw trackpad touch frames into edge gestures.
/// A gesture only starts when a single finger lands inside an edge zone.
final class GestureEngine {
    /// Physical width / height ratio of a typical MacBook trackpad.
    static let aspect = 1.55
    static let moveThreshold = 0.025
    static let tapDuration = 0.35
    /// Seconds after the last key press during which no gesture may start.
    static let typingDelay = 0.8

    var emit: (GestureEvent) -> Void = { _ in }

    private struct Session {
        var edge: Edge
        var startX: Double
        var startY: Double
        var startTime: Double
        var lastAxis: Double
        var moved = false
    }

    private var session: Session?
    private var blocked = false      // current contact is not an edge gesture
    private var wasDown = false

    func reset() {
        if let s = session { emit(.ended(s.edge, moved: s.moved)) }
        session = nil
        blocked = false
        wasDown = false
    }

    static func edge(atX x: Double, y: Double, width: Double) -> Edge? {
        let distances: [(Edge, Double)] = [
            (.left, x),
            (.right, 1 - x),
            (.bottom, y / aspect),
            (.top, (1 - y) / aspect),
        ]
        guard let nearest = distances.min(by: { $0.1 < $1.1 }), nearest.1 <= width else { return nil }
        return nearest.0
    }

    private static func axis(_ edge: Edge, x: Double, y: Double) -> Double {
        switch edge {
        case .left, .right: return y
        case .top, .bottom: return x / aspect   // normalise to physical length
        }
    }

    /// `secondsSinceKey` is only evaluated when the answer can change the outcome
    /// (a gesture is running or a single finger may start one), so ordinary pointing
    /// never pays for the system call behind it.
    func process(_ touches: [TouchPoint], time: Double, config: EngineConfig,
                 secondsSinceKey: @autoclosure () -> Double = .infinity) {
        let down = touches.filter { $0.state == 3 || $0.state == 4 }
        let keyMatters = session != nil || (down.count == 1 && !blocked && !wasDown)

        if config.typingGuard, keyMatters, secondsSinceKey() < Self.typingDelay {
            if let s = session { emit(.ended(s.edge, moved: s.moved)) }
            session = nil
            blocked = !down.isEmpty
            wasDown = !down.isEmpty
            return
        }

        if down.count > 1 {
            if let s = session { emit(.ended(s.edge, moved: s.moved)) }
            session = nil
            blocked = true
            wasDown = true
            return
        }

        if down.isEmpty {
            if let s = session {
                if !s.moved, config.tapsEnabled, time - s.startTime < Self.tapDuration {
                    emit(.tapped(s.edge))
                }
                emit(.ended(s.edge, moved: s.moved))
            }
            session = nil
            blocked = false
            wasDown = false
            return
        }

        let t = down[0]
        defer { wasDown = true }

        if session == nil {
            if blocked || wasDown { blocked = true; return }
            guard let edge = Self.edge(atX: t.x, y: t.y, width: config.edgeWidth),
                  config.enabledEdges.contains(edge) else {
                blocked = true
                return
            }
            session = Session(edge: edge, startX: t.x, startY: t.y, startTime: time,
                              lastAxis: Self.axis(edge, x: t.x, y: t.y))
            emit(.began(edge))
            return
        }

        guard var s = session else { return }
        if !s.moved {
            let dx = (t.x - s.startX), dy = (t.y - s.startY) / Self.aspect
            if (dx * dx + dy * dy).squareRoot() > Self.moveThreshold { s.moved = true }
        }
        if s.moved {
            let current = Self.axis(s.edge, x: t.x, y: t.y)
            let delta = current - s.lastAxis
            s.lastAxis = current
            if delta != 0 { emit(.slid(s.edge, delta)) }
        }
        session = s
    }
}
