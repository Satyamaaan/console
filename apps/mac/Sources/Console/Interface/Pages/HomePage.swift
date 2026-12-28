import ConsoleKit
import SwiftUI

/// Every utility's sections, in the user's order. One being dragged lifts off the page, and the rest dim behind it.
struct HomePage: View {
    let utilities: [any Utility]
    let sections: Sections
    @Environment(\.look) private var look

    var body: some View {
        let shown = utilities.indices.filter { utilities[$0].isShown }
        SectionStack(
            places: shown.map { sections.names.firstIndex(of: utilities[$0].name) ?? 0 }, lifted: lifted(in: shown)
        ) {
            ForEach(shown, id: \.self) { index in
                let utility = utilities[index], isLifted = sections.lifted?.name == utility.name
                UtilitySection(utility: utility, sections: sections)
                    .background {
                        look.card.fill(Theme.Palette.lifted).padding(-Theme.Space.compact)
                            .opacity(isLifted ? 1 : 0)
                    }
                    .opacity(sections.lifted == nil || isLifted ? 1 : Theme.Palette.behind)
                    .zIndex(sections.top == utility.name ? 1 : 0)
                    .onGeometryChange(for: CGFloat.self) {
                        $0.size.height
                    } action: {
                        sections.measure(utility.name, height: $0)
                    }
            }
        }
        .dropdowns()
        .onChange(of: shown, initial: true) {
            sections.hidden = Set(utilities.filter { !$0.isShown }.map(\.name))
        }
        .sensoryFeedback(.alignment, trigger: sections.names)
        // The panel can close with the button still down.
        .onDisappear { sections.drop() }
    }

    private func lifted(in shown: [Int]) -> (index: Int, top: CGFloat)? {
        guard let lifted = sections.lifted, let index = shown.firstIndex(where: { utilities[$0].name == lifted.name })
        else { return nil }
        return (index, lifted.top)
    }
}
