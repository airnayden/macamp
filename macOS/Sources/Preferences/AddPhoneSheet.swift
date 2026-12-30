// AddPhoneSheet — a picture for the phone's camera, and the same to type: an address and a
// code. The settings page closes it when a phone has used them.
import CoreImage
import DesignSystem
import SwiftUI

struct AddPhoneSheet: View {
    let remote: RemoteAccessModel

    @Environment(\.dismiss) private var dismiss

    @State private var place = RemoteAddresses.Place.home
    /// The five minutes are over. The model finds out only when somebody tries the code.
    @State private var isOver = false

    var body: some View {
        MetalSheet(
            title: SettingsStrings.addPhone,
            message: place == .home ? SettingsStrings.addPhoneMessage : SettingsStrings.addPhoneAway,
            width: 620
        ) {
            VStack(alignment: .leading, spacing: 18) {
                if remote.settings.remoteUsesTailscale, remote.addresses.tailscale != nil { placeChoice }
                HStack(alignment: .top, spacing: 26) {
                    PhonePicture(text: offer.flatMap {
                        remote.addresses.scanned(for: place, port: remote.port, token: $0.token)
                    })
                    ByHand(
                        address: remote.addresses.typed(for: place, port: remote.port),
                        otherAddress: remote.addresses.typedByNumber(for: place, port: remote.port),
                        code: offer?.code
                    )
                }
                SettingLine()
            }
        } keys: {
            state
            Spacer(minLength: 12)
            MetalButton(SettingsStrings.newCode, action: remote.offerCode)
                .accessibilityIdentifier("addPhone.new")
            MetalButton(RemoteStrings.done, isMain: true) { dismiss() }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("addPhone.done")
        }
        .onAppear(perform: remote.offerCode)
        .task(id: remote.offer) {
            isOver = false
            guard let offer = remote.offer else { return }
            try? await Task.sleep(for: .seconds(max(0, offer.ends.timeIntervalSinceNow)))
            if !Task.isCancelled { isOver = true }
        }
    }

    private var offer: RemotePairing.Offer? {
        isOver ? nil : remote.offer
    }

    private var placeChoice: some View {
        HiFiSegments(SettingsStrings.phonePlace, selection: $place, choices: [
            .init(.home, SettingsStrings.phoneAtHome, identifier: "addPhone.home"),
            .init(.away, SettingsStrings.phoneAway, identifier: "addPhone.away"),
        ])
    }

    @ViewBuilder
    private var state: some View {
        if offer != nil {
            HStack(spacing: 10) {
                HiFiLamp(isOn: true)
                SettingDetail(SettingsStrings.waitingForPhone)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("addPhone.state")
        } else {
            SettingNotice(
                kind: .warning,
                text: Text(remote.isBlocked ? SettingsStrings.codeIsBlocked : SettingsStrings.codeIsOver)
            )
            .accessibilityIdentifier("addPhone.state")
        }
    }
}

// MARK: - By hand

private struct ByHand: View {
    let address: String?
    let otherAddress: String?
    let code: String?

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingWords(title: SettingsStrings.pointCamera, detail: Text(SettingsStrings.pointCameraDetail))
            VStack(alignment: .leading, spacing: 10) {
                SettingWords(title: SettingsStrings.typeIt, detail: Text(SettingsStrings.typeAddress))
                Text(verbatim: address ?? "—")
                    .font(tokens.display(15))
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("addPhone.address")
                if let otherAddress { SettingDetail(SettingsStrings.otherAddress(otherAddress)) }
                SettingDetail(SettingsStrings.typeCode)
                    .padding(.top, 4)
                CodeDigits(code: code)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Six windows of black glass, in two groups that are easy to keep in mind.
private struct CodeDigits: View {
    /// `nil` once it is of no use any more.
    let code: String?

    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow

    var body: some View {
        let digits = Array(code ?? "––––––")
        HStack(spacing: 6) {
            ForEach(digits.indices, id: \.self) { index in
                let glass = RoundedRectangle(cornerRadius: 7, style: .continuous)
                Text(verbatim: String(digits[index]))
                    .font(tokens.display(25, bold: true))
                    .foregroundStyle(code == nil ? tokens.hifi.lampRing.color : glow.high.color)
                    .frame(width: 38, height: 46)
                    .background(tokens.hifi.glass.color, in: glass)
                    .overlay { glass.strokeBorder(tokens.hifi.glassBorder.color, lineWidth: 1) }
                    .padding(.leading, index == 3 ? 9 : 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(SettingsStrings.codeDigits(digits.map(String.init).joined(separator: " "))))
        .accessibilityIdentifier("addPhone.code")
    }
}

// MARK: - The picture

private struct PhonePicture: View {
    /// The address with the permission in it; `nil` once that is of no use any more.
    let text: String?

    private static let paper = Color(red: 1, green: 0.96, blue: 0.89)
    private static let side: CGFloat = 226

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Self.paper)
            if let text, let code = QRCode.image(of: text) {
                Image(decorative: code, scale: 1)
                    .interpolation(.none)
                    .resizable()
                    .blendMode(.multiply)
                    // A camera needs a rim of four squares to tell the code from what is around it.
                    .padding(24)
            } else {
                Image(systemName: "qrcode")
                    .font(.system(size: 90, weight: .light))
                    .foregroundStyle(.black.opacity(0.18))
            }
        }
        .frame(width: Self.side, height: Self.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(SettingsStrings.phonePicture))
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("addPhone.picture")
    }
}

enum QRCode {
    /// Eight pixels for every square, black on white, so it stays sharp at any size.
    static func image(of text: String) -> CGImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let squares = filter.outputImage else { return nil }
        let picture = squares.samplingNearest().transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        return CIContext().createCGImage(picture, from: picture.extent)
    }
}
