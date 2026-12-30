import SwiftUI

extension View {
    /// Lets a long scrolling text end softly instead of being cut off.
    func fadesAtEnds(_ length: CGFloat = 26) -> some View {
        mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: length)
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: length)
            }
        }
    }
}
