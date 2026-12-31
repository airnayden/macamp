// PaneSplit — the content of the main window between its two panes.
//
// A pane that opens or closes must not make a list lay itself out again for every frame of
// the slide: with covers, shades and a header that weighs what fits, one such pass takes
// longer than a frame has. So the content goes to its new place at once, in one pass, and
// only then do the panes slide: over it when they open, off it when they close.
//
// Settings and Sound come and go the same way. The screen they stand in front of stays as it
// is, out of sight, with its place in the list, instead of being built anew on the way back.
//
// What is on the move is state of this view alone, so that a slide does not go through the
// body of the whole window.
import SwiftUI

struct PaneSplit<Screen: View, Front: View, Sidebar: View, Panel: View>: View {
    /// How the panes should stand.
    let panes: WindowPanes
    /// How they would stand without ``front``, which is what `screen` is laid out for.
    let screenPanes: WindowPanes
    /// Whether ``front`` is up.
    let hasFront: Bool
    /// A click beside a pane that lies over the content.
    let onTapBeside: () -> Void
    let screen: Screen
    /// Settings or Sound, `EmptyView` without either.
    let front: Front
    /// Both are handed how the panes stand at this moment, which follows `panes` in a slide.
    @ViewBuilder let sidebar: (WindowPanes) -> Sidebar
    @ViewBuilder let panel: (WindowPanes) -> Panel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stand: Stand?

    /// What can be seen right now.
    private struct Stand: Equatable {
        var panes: WindowPanes
        var hasFront: Bool
    }

    private var goal: Stand {
        Stand(panes: panes, hasFront: hasFront)
    }

    /// A pane lies over the content, and a click beside it only closes that pane. Nor may
    /// VoiceOver find what is behind it, in place of the pane's own buttons.
    private var isUnderPane: Bool {
        panes.isSidebarOverContent || panes.isPanelOverContent
    }

    var body: some View {
        let stand = stand ?? goal
        ZStack(alignment: .leading) {
            screen
                .opacity(stand.hasFront ? 0 : 1)
                .allowsHitTesting(!hasFront)
                .hiddenFromAssistants(while: hasFront || isUnderPane)
                // Nor may the keys reach a list nobody sees.
                .disabled(hasFront)
                .padding(.leading, screenPanes.leading)
                .padding(.trailing, screenPanes.trailing)
                .clipShape(BetweenPanes(stand.panes))
            front
                .opacity(stand.hasFront ? 1 : 0)
                .allowsHitTesting(hasFront)
                .hiddenFromAssistants(while: isUnderPane)
                // Never the panel: `panes` leaves it out for as long as this is up, and
                // making room for it on the way out would be work for nothing.
                .padding(.leading, panes.leading)
                .clipShape(BetweenPanes(stand.panes))
            if isUnderPane {
                Color.black.opacity(0.001)
                    .onTapGesture(perform: onTapBeside)
                    .accessibilityHidden(true)
            }
            sidebar(stand.panes)
            panel(stand.panes)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .onChange(of: goal) { before, _ in
            if self.stand == nil { self.stand = before }
            // Once the content stands in its new place. In the same pass the slide would
            // already be half over by the time the first frame of it is drawn.
            DispatchQueue.main.async {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { self.stand = goal }
            }
        }
    }
}

/// The part of the window neither pane covers.
private struct BetweenPanes: Shape {
    private var edges: AnimatablePair<CGFloat, CGFloat>

    init(_ panes: WindowPanes) {
        edges = AnimatablePair(panes.leading, panes.trailing)
    }

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { edges }
        set { edges = newValue }
    }

    nonisolated func path(in rect: CGRect) -> Path {
        Path(CGRect(
            x: rect.minX + edges.first,
            y: rect.minY,
            width: max(0, rect.width - edges.first - edges.second),
            height: rect.height
        ))
    }
}

/// Takes whatever room it is given without asking what stands in it.
///
/// A window asks its content for its smallest size after every change, and a stack passes
/// that on to everything inside it, down to the last label.
struct FillsWindow: Layout {
    let smallest: CGSize

    func sizeThatFits(proposal: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
        let size = proposal.replacingUnspecifiedDimensions(by: smallest)
        return CGSize(width: max(smallest.width, size.width), height: max(smallest.height, size.height))
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}
