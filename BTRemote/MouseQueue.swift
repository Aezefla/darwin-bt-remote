import Foundation

/// pending mouse input: motion adds up while the radio is busy, button changes keep their order
struct MouseQueue {
    private struct Entry {
        var buttons: MouseButtons
        var dX = 0
        var dY = 0
        var wheel = 0
        var pan = 0
        var isButtonChange = false

        var hasMotion: Bool {
            dX != 0 || dY != 0 || wheel != 0 || pan != 0
        }
    }

    /// bounds how far the pointer can lag behind the finger
    private static let limit = 127 * 4

    private(set) var buttons: MouseButtons = []
    private var entries: [Entry] = []
    private var needsRest = false
    private var idleFrames = 0
    /// a closing empty report is only worth sending once the finger has stopped
    private static let framesBeforeRest = 8

    var isEmpty: Bool {
        entries.isEmpty && !needsRest
    }

    /// more motion than one report can carry, with no click waiting behind it
    var isBacklogged: Bool {
        guard entries.count == 1, let entry = entries.first, !entry.isButtonChange else { return false }
        return max(abs(entry.dX), abs(entry.dY)) >= 127
    }

    mutating func add(dX: Int = 0, dY: Int = 0, wheel: Int = 0, pan: Int = 0) {
        guard dX != 0 || dY != 0 || wheel != 0 || pan != 0 else { return }
        if entries.isEmpty { entries.append(Entry(buttons: buttons)) }
        let last = entries.count - 1
        entries[last].dX = Self.bound(entries[last].dX + dX)
        entries[last].dY = Self.bound(entries[last].dY + dY)
        entries[last].wheel = Self.bound(entries[last].wheel + wheel)
        entries[last].pan = Self.bound(entries[last].pan + pan)
    }

    mutating func setButtons(_ new: MouseButtons) {
        guard new != buttons else { return }
        buttons = new
        entries.append(Entry(buttons: new, isButtonChange: true))
    }

    /// next report to send, or nil when there is nothing left
    mutating func next() -> MouseReport? {
        guard !entries.isEmpty else {
            guard needsRest else { return nil }
            idleFrames += 1
            guard idleFrames >= Self.framesBeforeRest else { return nil }
            needsRest = false
            return MouseReport(buttons: buttons)
        }
        idleFrames = 0
        let entry = entries[0]
        // evens out touches that arrive two in one frame and none in the next, unless a click is waiting
        let smooths = entries.count == 1
        // a button change goes first and alone, so a click never lands mid-move
        if entry.isButtonChange {
            entries[0].isButtonChange = false
            if !entries[0].hasMotion { entries.removeFirst() }
            needsRest = false
            return MouseReport(buttons: entry.buttons)
        }
        let report = MouseReport(
            buttons: entry.buttons,
            dX: Self.take(&entries[0].dX, smooths: smooths),
            dY: Self.take(&entries[0].dY, smooths: smooths),
            wheel: Self.take(&entries[0].wheel),
            pan: Self.take(&entries[0].pan)
        )
        if !entries[0].hasMotion { entries.removeFirst() }
        needsRest = true
        return report
    }

    private static func bound(_ value: Int) -> Int {
        max(-limit, min(limit, value))
    }

    private static func take(_ value: inout Int, smooths: Bool = false) -> Int8 {
        let wanted = smooths && abs(value) > 2 ? Int((Double(value) * 0.5).rounded()) : value
        let part = max(-127, min(127, wanted))
        value -= part
        return Int8(part)
    }
}
