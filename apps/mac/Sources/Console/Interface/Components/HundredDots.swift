import SwiftUI

/// A dot for every percent, lit from the left. A column fills from the bottom up before the next one starts.
struct HundredDots: Shape {
    let rows: Int
    /// From 0 to 1.
    var share: Double
    /// The dots that aren't lit instead.
    var isRest = false
    /// Only the column this far along, from 0 to 1, lit or not.
    var column: Double?
    /// A column to leave out, for one drawn over it.
    var without: Double?
    /// Squares, for Mono.
    var isSquare = false

    static let count = 100
    var columns: Int { Self.count / rows }
    /// Anything used shows, and it's only full once it is.
    var lit: Int {
        guard share > 0 else { return 0 }
        return share >= 1 ? Self.count : min(max(Int((share * Double(Self.count)).rounded()), 1), Self.count - 1)
    }

    func place(of share: Double) -> Int { min(max(Int(share * Double(columns)), 0), columns - 1) }

    var animatableData: Double {
        get { share }
        set { share = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let step = min(rect.width / CGFloat(columns), rect.height / CGFloat(rows))
        let side = 2 * step * Theme.Dot.radius
        return Path { path in
            let only = column.map(place(of:)), gap = without.map(place(of:))
            let range = only.map { $0 * rows..<($0 + 1) * rows } ?? (isRest ? lit..<Self.count : 0..<lit)
            for index in range where index / rows != gap {
                let spot = CGRect(
                    x: rect.minX + CGFloat(index / rows) * step + (step - side) / 2,
                    y: rect.minY + CGFloat(rows - 1 - index % rows) * step + (step - side) / 2, width: side,
                    height: side)
                if isSquare { path.addRect(spot) } else { path.addEllipse(in: spot) }
            }
        }
    }
}
