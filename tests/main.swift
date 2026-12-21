import Foundation

var failures = 0
func check(_ condition: Bool, _ name: String) {
    if condition { print("PASS \(name)") } else { print("FAIL \(name)"); failures += 1 }
}

func touch(_ x: Double, _ y: Double, id: Int32 = 1, state: Int32 = 4) -> TouchPoint {
    TouchPoint(id: id, x: x, y: y, state: state)
}

func run(_ frames: [[TouchPoint]], config: EngineConfig = EngineConfig(), step: Double = 0.01) -> [GestureEvent] {
    let engine = GestureEngine()
    var events: [GestureEvent] = []
    engine.emit = { events.append($0) }
    for (i, frame) in frames.enumerated() { engine.process(frame, time: Double(i) * step, config: config) }
    return events
}

func slides(_ events: [GestureEvent], _ edge: Edge) -> Double {
    events.reduce(0) { sum, e in if case .slid(edge, let d) = e { return sum + d } else { return sum } }
}

// Right edge, slide up -> positive delta, whole travel counted
var frames: [[TouchPoint]] = (0...20).map { [touch(0.97, 0.2 + Double($0) * 0.03)] } + [[]]
var events = run(frames)
check(events.first == .began(.right), "right edge starts a session")
check(abs(slides(events, .right) - 0.6) < 0.001, "right edge slide up totals 0.6")
check(!events.contains(.tapped(.right)), "slide is not a tap")

// Slide down -> negative
frames = (0...10).map { [touch(0.97, 0.9 - Double($0) * 0.03)] } + [[]]
check(slides(run(frames), .right) < 0, "right edge slide down is negative")

// Left edge
frames = (0...10).map { [touch(0.02, 0.2 + Double($0) * 0.03)] } + [[]]
check(slides(run(frames), .left) > 0, "left edge slides")

// Bottom and top edge use x
frames = (0...10).map { [touch(0.3 + Double($0) * 0.04, 0.02)] } + [[]]
check(slides(run(frames), .bottom) > 0, "bottom edge slide right is positive")
frames = (0...10).map { [touch(0.8 - Double($0) * 0.04, 0.98)] } + [[]]
check(slides(run(frames), .top) < 0, "top edge slide left is negative")

// Centre touches never trigger
frames = (0...10).map { [touch(0.5, 0.3 + Double($0) * 0.03)] } + [[]]
check(run(frames).isEmpty, "centre swipe is ignored")

// Starting in the centre and drifting into the edge does not trigger
frames = (0...20).map { [touch(0.5 + Double($0) * 0.025, 0.5)] } + [[]]
check(run(frames).isEmpty, "drift into edge zone is ignored")

// Tap
events = run([[touch(0.97, 0.5)], [touch(0.97, 0.5)], []])
check(events.contains(.tapped(.right)), "quick tap on right edge")
events = run([[touch(0.5, 0.98)], []])
check(events.contains(.tapped(.top)), "quick tap on top edge")

// Slow press is not a tap
events = run([[touch(0.97, 0.5)], [touch(0.97, 0.5)], []], step: 0.5)
check(!events.contains(.tapped(.right)), "long press is not a tap")

// Taps can be disabled
var config = EngineConfig(); config.tapsEnabled = false
check(!run([[touch(0.97, 0.5)], []], config: config).contains(.tapped(.right)), "taps disabled")

// Disabled edge
config = EngineConfig(); config.enabledEdges.remove(.right)
frames = (0...10).map { [touch(0.97, 0.2 + Double($0) * 0.03)] } + [[]]
check(run(frames, config: config).isEmpty, "disabled edge ignored")

// Two fingers cancel the gesture
frames = [[touch(0.97, 0.3)], [touch(0.97, 0.35)], [touch(0.97, 0.4), touch(0.5, 0.5, id: 2)], [touch(0.97, 0.5), touch(0.5, 0.5, id: 2)], []]
events = run(frames)
check(events.contains(.ended(.right, moved: true)), "second finger ends the gesture")
check(!events.contains(.tapped(.right)), "second finger is not a tap")

// A second finger arriving right after the first never starts a slide
frames = [[touch(0.97, 0.5)], [touch(0.97, 0.5), touch(0.9, 0.5, id: 2)], [touch(0.97, 0.7), touch(0.9, 0.7, id: 2)], []]
check(slides(run(frames), .right) == 0, "two-finger scroll from the edge does not slide")

// Edge width setting
config = EngineConfig(); config.edgeWidth = 0.06
check(run([[touch(0.9, 0.5)], []], config: config).isEmpty, "narrow edge width excludes x=0.9")
check(!run([[touch(0.99, 0.5)], []], config: config).isEmpty, "narrow edge width includes x=0.99")

// Hovering touches (state 2) do not count
check(run([[touch(0.97, 0.5, state: 2)], []]).isEmpty, "hover is ignored")

// Typing guard: a palm on the edge right after a key press never starts a gesture
do {
    let engine = GestureEngine(); var ev: [GestureEvent] = []; engine.emit = { ev.append($0) }
    for i in 0...10 { engine.process([touch(0.97, 0.2 + Double(i) * 0.03)], time: Double(i) * 0.01, config: EngineConfig(), secondsSinceKey: 0.2) }
    check(ev.isEmpty, "no gesture right after typing")
    engine.process([touch(0.97, 0.5)], time: 1.0, config: EngineConfig(), secondsSinceKey: 5)
    check(ev.isEmpty, "contact that began during typing stays blocked after typing stops")
    engine.process([], time: 1.1, config: EngineConfig(), secondsSinceKey: 5)
    engine.process([touch(0.97, 0.5)], time: 2.0, config: EngineConfig(), secondsSinceKey: 5)
    check(ev.first == .began(.right), "gesture works again after a fresh touch")
}
do {
    let engine = GestureEngine(); var ev: [GestureEvent] = []; engine.emit = { ev.append($0) }
    engine.process([touch(0.97, 0.3)], time: 0, config: EngineConfig(), secondsSinceKey: 9)
    engine.process([touch(0.97, 0.4)], time: 0.1, config: EngineConfig(), secondsSinceKey: 9)
    engine.process([touch(0.97, 0.5)], time: 0.2, config: EngineConfig(), secondsSinceKey: 0.01)
    check(ev.contains(.ended(.right, moved: true)), "key press during a gesture cancels it")
    var off = EngineConfig(); off.typingGuard = false
    let e2 = GestureEngine(); var ev2: [GestureEvent] = []; e2.emit = { ev2.append($0) }
    e2.process([touch(0.97, 0.3)], time: 0, config: off, secondsSinceKey: 0.1)
    check(ev2.first == .began(.right), "guard can be turned off")
}

// Edge layout: any control on any edge
do {
    let d = Edge.defaultLayout
    check(d.count == 4 && Set(d.values).count == 4, "default layout uses each control once")
    let moved = EdgeLayout.assign(.volume, to: .top, in: d)
    check(moved[.top] == .volume, "volume can be put on the top edge")
    check(moved[.right] == .seek, "the control that was on top swaps to the edge volume left")
    check(Set(moved.values).count == moved.count, "a control never sits on two edges")
    let cleared = EdgeLayout.assign(nil, to: .left, in: d)
    check(cleared[.left] == nil && cleared.count == 3, "an edge can be switched off")
    let onFree = EdgeLayout.assign(.brightness, to: .left, in: cleared)
    check(onFree[.left] == .brightness, "a control can be put back on a free edge")
    let toFree = EdgeLayout.assign(.volume, to: .left, in: cleared)
    check(toFree[.left] == .volume && toFree[.right] == nil, "moving to a free edge leaves the old edge off")
    let again = EdgeLayout.assign(.volume, to: .right, in: d)
    check(again == d, "assigning a control to its own edge changes nothing")
    check(EdgeLayout.decode(EdgeLayout.encode(moved)) == moved, "layout survives save and load")
    check(EdgeLayout.decode(["top": "volume", "left": "volume", "right": "nonsense"]).count == 1, "bad or duplicate saved values are dropped")
    check(Control.volume.tapDetail != nil && Control.brightness.tapDetail == nil, "only volume and seek have tap actions")
}

print(failures == 0 ? "ALL PASSED" : "\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
