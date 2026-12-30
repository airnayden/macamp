// NumberTubes — the clock of the tube look: a glass tube for each figure, with the figure
// bent out of glowing wire inside.
import DesignSystem
import SwiftUI

struct NumberTubes: View {
    let text: String
    let size: NumberTubeSize
    var isLit = true

    var body: some View {
        HStack(alignment: .bottom, spacing: NumberTubeSize.spacing) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, character in
                if character == ":" {
                    Colon(size: size, isLit: isLit)
                } else {
                    NumberTube(figure: character, size: size, isLit: isLit)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: text))
    }
}

/// One of the glass tubes that each show a figure of the clock.
struct NumberTubeSize: Equatable {
    static let spacing: CGFloat = 2

    let width: CGFloat

    var height: CGFloat {
        width * 2.3
    }

    var colonWidth: CGFloat {
        (width * 0.3).rounded()
    }

    func width(ofDigits digits: Int, colons: Int) -> CGFloat {
        CGFloat(digits) * width + CGFloat(colons) * colonWidth + CGFloat(digits + colons - 1) * Self.spacing
    }
}

private enum Wire {
    static let light = ColorValue(hex: 0xFFC98A).color
    static let glow = ColorValue(hex: 0xFF6A1E).color
}

private struct NumberTube: View {
    let figure: Character
    let size: NumberTubeSize
    let isLit: Bool

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                // The figures that are not lit stand behind it in the same tube.
                Text(verbatim: "8").foregroundStyle(ColorValue(hex: 0xC98A5A, opacity: 0.1).color)
                if isLit {
                    Text(verbatim: String(figure))
                        .foregroundStyle(Wire.light)
                        .shadow(color: Wire.glow, radius: size.width * 0.06)
                        .shadow(color: Wire.glow, radius: size.width * 0.22)
                }
            }
            .font(.system(size: size.width * 1.12, weight: .light, design: .rounded))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, size.width * 0.18)
            .background { glass }
            Rectangle()
                .fill(LinearGradient(stops: Brass.turned, startPoint: .leading, endPoint: .trailing))
                .frame(height: max(2, size.width * 0.09))
            Rectangle()
                .fill(ColorValue(hex: 0x17100C).color)
                .frame(height: max(2, size.width * 0.1))
                .padding(.horizontal, 1)
        }
        .frame(width: size.width, height: size.height)
    }

    private var glass: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: size.width / 2, bottomLeadingRadius: 1,
            bottomTrailingRadius: 1, topTrailingRadius: size.width / 2,
            style: .continuous
        )
        return shape
            .fill(LinearGradient(
                stops: [
                    Gradient.Stop(color: ColorValue(hex: 0x4A3E44).color, location: 0),
                    Gradient.Stop(color: ColorValue(hex: 0x120B0B).color, location: 0.24),
                    Gradient.Stop(color: ColorValue(hex: 0x120B0B).color, location: 0.76),
                    Gradient.Stop(color: ColorValue(hex: 0x3A2E32).color, location: 1),
                ],
                startPoint: .leading,
                endPoint: .trailing
            ))
            .overlay {
                if isLit {
                    RadialGradient(
                        colors: [Wire.glow.opacity(0.34), Wire.glow.opacity(0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: size.width * 0.9
                    )
                    .clipShape(shape)
                }
            }
            .overlay { shape.strokeBorder(.white.opacity(0.16), lineWidth: 0.8) }
            .overlay(alignment: .topLeading) {
                Capsule()
                    .fill(.white.opacity(0.28))
                    .frame(width: max(1, size.width * 0.05), height: size.height * 0.34)
                    .offset(x: size.width * 0.13, y: size.height * 0.19)
            }
    }
}

private struct Colon: View {
    let size: NumberTubeSize
    let isLit: Bool

    var body: some View {
        VStack(spacing: size.height * 0.16) {
            ForEach(0 ..< 2, id: \.self) { _ in
                Circle()
                    .fill(isLit ? Wire.light : ColorValue(hex: 0x4A3A30).color)
                    .shadow(color: isLit ? Wire.glow : .clear, radius: 4)
                    .frame(width: size.width * 0.13)
            }
        }
        .frame(width: size.colonWidth, height: size.height)
    }
}

#Preview {
    HStack(spacing: 30) {
        NumberTubes(text: "1:42", size: NumberTubeSize(width: 34))
        NumberTubes(text: "1:02:42", size: NumberTubeSize(width: 18))
        NumberTubes(text: "0:00", size: NumberTubeSize(width: 22), isLit: false)
    }
    .padding(30)
    .background { MetalSurface() }
    .preferredColorScheme(.dark)
}
