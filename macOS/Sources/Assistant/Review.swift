// Review — looking at a suggestion before anything is saved.
//
// Whatever the assistant proposes waits in the `ProposalStore` and changes nothing. Opening
// one puts it into the right panel, over whatever stood there, from any screen. Closing it
// leaves it waiting: it is still on the assistant's screen.
import ViewModels

extension NavigationModel {
    func review(_ proposal: AIProposal) {
        leaveDetour()
        closeNowPlaying()
        nextProposal = nil
        pendingProposal = proposal
    }

    /// One after the other.
    ///
    /// - Parameter next: asked whenever one has been dealt with; `nil` once there are no more.
    func review(_ proposal: AIProposal, then next: @escaping @MainActor () -> AIProposal?) {
        review(proposal)
        nextProposal = next
    }

    /// It has been saved or skipped, so the next one in line takes its place.
    func finishReview() {
        pendingProposal = nextProposal?()
        if pendingProposal == nil { nextProposal = nil }
    }

    /// Puts it away undecided, together with those behind it.
    func closeReview() {
        nextProposal = nil
        guard pendingProposal != nil else { return }
        pendingProposal = nil
    }
}
