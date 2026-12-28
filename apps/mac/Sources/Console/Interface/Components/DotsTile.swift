import ConsoleKit
import SwiftUI

/// A reading as a picture of how full it is, with no number, in every theme: a hundred dots over its name and value.
/// A line of them marks how much of its time has passed: dots past it are being used up faster than time goes.
struct DotsTile: View {
    let meter: Meter
    @Environment(\.look) private var look

    private var rows: Int { look == .glass ? Theme.Dot.fieldRows : Theme.Dot.fieldRowsLow }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            field
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: Theme.Space.lines) {
                Name(meter.title)
                Text(meter.value).font(look == .mono ? Theme.Typeface.sublabel : Theme.Typeface.detail)
                    .foregroundStyle(.secondary)
                    .textTransition(meter.value)
            }
        }
        .lineLimit(1)
        .padding(Theme.Space.inset)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: look.cardHeight)
        .glass(look.glass, in: look.card)
        .accessibilityValue(meter.short)
    }

    private var field: some View {
        let share = meter.share ?? 0
        let lit = HundredDots(rows: rows, share: share, without: meter.elapsed, isSquare: look == .mono)
        var rest = lit
        rest.isRest = true
        var now = lit
        now.column = meter.elapsed
        now.without = nil
        return rest.fill(Theme.Dot.off)
            .overlay { lit.fill(Theme.Palette.on) }
            .overlay { if meter.elapsed != nil { now.fill(Theme.Palette.now) } }
            .animation(Theme.Motion.reading, value: share)
            .aspectRatio(CGFloat(lit.columns) / CGFloat(rows), contentMode: .fit)
    }
}
