import Foundation

// checks the touchpad logic without a phone: run LogicTests/run.sh

var failures = 0
var checks = 0

@MainActor func check(_ condition: Bool, _ what: String) {
    checks += 1
    if !condition {
        failures += 1
        print("FAIL: \(what)")
    }
}

let frame = 1.0 / 60

func point(_ x: Double, _ y: Double) -> CGPoint {
    CGPoint(x: x, y: y)
}

func isMove(_ action: PadTracker.Action?) -> Bool {
    if case .move = action { return true }
    return false
}

func isScroll(_ action: PadTracker.Action?) -> Bool {
    if case .scroll = action { return true }
    return false
}

// MARK: pointer

do {
    var pad = PadTracker()
    pad.fingersDown(total: 1, time: 0)
    var moves: [CGPoint] = []
    for i in 1 ... 10 {
        if case let .move(delta, _) = pad.moved(point(2, 0), time: Double(i) * frame) { moves.append(delta) }
    }
    check(moves.count >= 7, "the pointer starts early")
    check((moves.first?.x ?? 99) <= 2, "the pointer starts without a jump")
}

do {
    var pad = PadTracker()
    pad.fingersDown(total: 1, time: 0)
    check(pad.moved(point(1.5, 1), time: frame) == nil, "a shaky tap does not move")
    check(pad.fingersUp(remaining: 0, time: 0.1) == .tap(fingers: 1), "a shaky tap clicks")
}

do {
    var pad = PadTracker()
    pad.fingersDown(total: 1, time: 0)
    check(pad.held() == .dragBegan, "holding still starts a drag")
    check(isMove(pad.moved(point(3, 0), time: 0.7)), "a drag moves")
    check(pad.fingersUp(remaining: 0, time: 0.8) == .dragEnded, "lifting ends the drag")
}

do {
    var pad = PadTracker()
    pad.fingersDown(total: 1, time: 0)
    _ = pad.held()
    check(pad.cancel() == .dragEnded, "a cancelled drag still releases the button")
}

do {
    var pointer = PointerTracker()
    var total = 0
    for _ in 0 ..< 100 { total += pointer.add(point(0.1, 0), speed: 0, sensitivity: 1).dx }
    check(abs(total - 6) <= 1, "slow motion is not rounded away")
}

// MARK: two fingers

do {
    var pad = PadTracker()
    pad.fingersDown(total: 1, time: 0)
    pad.fingersDown(total: 2, time: 0.02)
    check(pad.fingersUp(remaining: 1, time: 0.1) == nil, "a two-finger tap waits for both fingers")
    check(pad.moved(point(8, 0), time: 0.12) == nil, "the finger left by a two-finger tap does not move the pointer")
    check(pad.fingersUp(remaining: 0, time: 0.15) == .tap(fingers: 2), "a two-finger tap survives an uneven lift")
}

do {
    var pad = PadTracker()
    pad.fingersDown(total: 2, time: 0)
    check(isScroll(pad.moved(point(0, 10), time: frame)), "two fingers scroll")
    if case .scrollEnded = pad.fingersUp(remaining: 1, time: 2 * frame) {} else { check(false, "lifting one finger ends the scroll") }
    check(pad.moved(point(0, 10), time: 3 * frame) == nil, "the finger left by a scroll does not move the pointer")
    pad.fingersDown(total: 2, time: 4 * frame)
    check(isScroll(pad.moved(point(0, 10), time: 5 * frame)), "a finger that comes back scrolls again")
    _ = pad.fingersUp(remaining: 1, time: 6 * frame)
    pad.fingersDown(total: 2, time: 7 * frame)
    check(pad.fingersUp(remaining: 1, time: 8 * frame) == nil, "coming back without moving does nothing")
    check(pad.moved(point(9, 0), time: 9 * frame) == nil, "nor does it free the pointer")
    check(pad.fingersUp(remaining: 0, time: 10 * frame) == nil, "a scroll never ends in a click")
}

do {
    var pad = PadTracker()
    pad.fingersDown(total: 1, time: 0)
    check(isMove(pad.moved(point(20, 0), time: frame)), "one finger moves")
    pad.fingersDown(total: 2, time: 2 * frame)
    _ = pad.fingersUp(remaining: 1, time: 3 * frame)
    check(isMove(pad.moved(point(3, 0), time: 4 * frame)), "brushing the pad with a second finger does not freeze the pointer")
}

// MARK: queue

func drain(_ queue: inout MouseQueue) -> [MouseReport] {
    var reports: [MouseReport] = []
    for _ in 0 ..< 1000 where !queue.isEmpty {
        if let report = queue.next() { reports.append(report) }
    }
    return reports
}

do {
    var queue = MouseQueue()
    queue.add(dX: 300, dY: -45)
    queue.setButtons(.left)
    queue.setButtons([])
    queue.add(dX: 10)
    let reports = drain(&queue)
    check(queue.isEmpty, "the queue empties")
    check(reports.reduce(0) { $0 + Int($1.dX) } == 310, "no sideways motion is lost")
    check(reports.reduce(0) { $0 + Int($1.dY) } == -45, "no vertical motion is lost")
    check(reports.filter { $0.buttons == .left } == [MouseReport(buttons: .left)], "a click never mixes with motion")
    let press = reports.firstIndex { $0.buttons == .left } ?? 0
    check(reports[..<press].reduce(0) { $0 + Int($1.dX) } == 300, "motion before a click arrives before it")
    check(reports.last == .zero, "it closes with an empty report")
}

do {
    var queue = MouseQueue()
    queue.add(dX: 300)
    check(queue.isBacklogged, "a flick is a backlog")
    queue.setButtons(.left)
    check(!queue.isBacklogged, "a waiting click is never rushed")
}

/// plays a flick through the queue the way `MouseLink` does, and measures how it trails the finger
func flick(perFrame: Int, reportsPerFrame: Int) -> (lost: Int, framesAfterStop: Int) {
    var queue = MouseQueue()
    var sent = 0
    let frames = 12
    func send() {
        if let report = queue.next() { sent += Int(report.dX) }
        for _ in 1 ..< max(reportsPerFrame, 1) where queue.isBacklogged {
            if let report = queue.next() { sent += Int(report.dX) }
        }
    }
    for _ in 0 ..< frames {
        queue.add(dX: perFrame)
        send()
    }
    var after = 0
    var last = 0
    for i in 1 ... 60 {
        let before = sent
        send()
        if sent != before { last = i }
    }
    after = last
    return (perFrame * frames - sent, after)
}

do {
    let before = flick(perFrame: 230, reportsPerFrame: 1)
    let now = flick(perFrame: 230, reportsPerFrame: 2)
    print("fast flick, one report per frame: \(before.lost) steps lost, \(before.framesAfterStop) frames of trail")
    print("fast flick, two reports per frame: \(now.lost) steps lost, \(now.framesAfterStop) frames of trail")
    check(now.lost == 0, "a fast flick loses nothing")
    check(now.framesAfterStop < before.framesAfterStop, "the pointer stops sooner after a flick")
}

// MARK: scrolling

do {
    var scroll = ScrollTracker()
    var pan = 0
    var wheel = 0
    for _ in 0 ..< 20 {
        let step = scroll.add(point(2, 10), sensitivity: 1)
        wheel += Int(step.wheel)
        pan += Int(step.pan)
    }
    check(wheel < 0 && pan == 0, "scrolling stays on one axis")
    guard var momentum = ScrollMomentum(velocity: point(300, 1500), tracker: scroll, sensitivity: 1) else {
        fatalError("a fast scroll must glide")
    }
    var steps: [Int] = []
    while !momentum.isFinished, steps.count < 2000 {
        let step = momentum.advance(frame)
        check(step.pan == 0, "the glide stays on one axis")
        steps.append(Int(step.wheel))
    }
    check(steps.count < 2000, "the glide stops")
    check(abs(steps.prefix(10).reduce(0, +)) > abs(steps.suffix(10).reduce(0, +)), "the glide slows down")
    check(ScrollMomentum(velocity: point(0, 20), tracker: scroll, sensitivity: 1) == nil, "a still finger does not glide")
}

// MARK: taught spot

do {
    var recorder = SpotRecorder()
    recorder.push(dX: 100, dY: -30)
    var x = 0
    var y = 0
    while let report = recorder.next() {
        x += Int(report.dX)
        y += Int(report.dY)
    }
    let replay = recorder.spot.travelReports
    check(replay.reduce(0) { $0 + Int($1.dX) } == x && replay.reduce(0) { $0 + Int($1.dY) } == y, "a spot replays what was taught")
    check(ScreenSpot(recorder.spot.text) == recorder.spot, "a spot survives being saved")
    check(ScreenSpot("1,2") == nil, "a broken spot is refused")
}

print("\(checks - failures) of \(checks) checks passed")
exit(failures == 0 ? 0 : 1)
