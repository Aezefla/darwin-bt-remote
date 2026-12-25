import CoreGraphics
import Foundation

/// a place on the device's screen, as pointer steps from its top-left corner
struct ScreenSpot: Equatable {
    /// iOS speeds up the pointer by report size, so both sizes are fixed and counted apart
    static let coarse = 24
    static let fine = 4

    var coarseX = 0
    var fineX = 0
    var coarseY = 0
    var fineY = 0

    init() {}

    init?(_ text: String) {
        let parts = text.split(separator: ",").compactMap { Int($0) }
        guard parts.count == 4 else { return nil }
        (coarseX, fineX, coarseY, fineY) = (parts[0], parts[1], parts[2], parts[3])
    }

    var text: String {
        "\(coarseX),\(fineX),\(coarseY),\(fineY)"
    }

    /// pushes the pointer into the top-left corner, sideways first to stay clear of the top edge
    static var cornerReports: [MouseReport] {
        [.zero] + Array(repeating: MouseReport(dX: -127), count: 24)
            + Array(repeating: MouseReport(dY: -127), count: 16)
            + Array(repeating: .zero, count: 4)
    }

    var travelReports: [MouseReport] {
        Self.steps(coarseX, Self.coarse) { MouseReport(dX: $0) }
            + Self.steps(coarseY, Self.coarse) { MouseReport(dY: $0) }
            + Self.steps(fineX, Self.fine) { MouseReport(dX: $0) }
            + Self.steps(fineY, Self.fine) { MouseReport(dY: $0) }
    }

    var tapReports: [MouseReport] {
        Self.cornerReports + travelReports
            + Array(repeating: .zero, count: 6)
            + Array(repeating: MouseReport(buttons: .left), count: 4)
            + [.zero]
    }

    private static func steps(_ count: Int, _ size: Int, _ report: (Int8) -> MouseReport) -> [MouseReport] {
        Array(repeating: report(Int8(count < 0 ? -size : size)), count: abs(count))
    }
}

/// moves the pointer in the same fixed steps a spot replays, and counts them
struct SpotRecorder {
    private static let limit: CGFloat = 400

    private(set) var spot = ScreenSpot()
    private var x: CGFloat = 0
    private var y: CGFloat = 0

    var hasPending: Bool {
        max(abs(x), abs(y)) >= CGFloat(ScreenSpot.fine)
    }

    mutating func push(dX: Int, dY: Int) {
        x = max(-Self.limit, min(Self.limit, x + CGFloat(dX)))
        y = max(-Self.limit, min(Self.limit, y + CGFloat(dY)))
    }

    /// one axis per report, so every step travels the same distance when replayed
    mutating func next() -> MouseReport? {
        guard hasPending else { return nil }
        if abs(x) >= abs(y) {
            let step = Self.take(&x, &spot.coarseX, &spot.fineX)
            return MouseReport(dX: step)
        }
        let step = Self.take(&y, &spot.coarseY, &spot.fineY)
        return MouseReport(dY: step)
    }

    private static func take(_ value: inout CGFloat, _ coarse: inout Int, _ fine: inout Int) -> Int8 {
        let sign = value < 0 ? -1 : 1
        let isCoarse = abs(value) >= CGFloat(ScreenSpot.coarse)
        let size = isCoarse ? ScreenSpot.coarse : ScreenSpot.fine
        if isCoarse { coarse += sign } else { fine += sign }
        value -= CGFloat(sign * size)
        return Int8(sign * size)
    }
}
