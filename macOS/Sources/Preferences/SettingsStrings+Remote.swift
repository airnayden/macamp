// SettingsStrings+Remote — the words of the settings for the phone remote and of its window
// "Add a phone". What the page on the phone says is in `RemoteStrings`.
import Foundation

extension SettingsStrings {
    static let remote = LocalizedStringResource(
        "app.settings.remote.title",
        defaultValue: "Phone remote",
        comment: "Name of a page of the settings, in a narrow list of them. Short"
    )

    static let phoneRemote = LocalizedStringResource(
        "app.settings.remote.use",
        defaultValue: "Control MacAMP from a phone",
        comment: "Setting: the web page a phone controls the music with"
    )

    static let phoneRemoteDetail = LocalizedStringResource(
        "app.settings.remote.use.detail",
        defaultValue: """
        In the browser of any phone, tablet or computer on the same Wi-Fi. There is nothing to install, and the music plays on this Mac.
        """,
        comment: "What the phone remote does"
    )

    static let phoneRemoteWords = LocalizedStringResource(
        "app.settings.remote.use.words",
        defaultValue: "wifi, web, browser, iphone, android, qr, code, address",
        comment: "Extra words the phone remote is found by, separated by commas"
    )

    static let remoteStarting = LocalizedStringResource(
        "app.settings.remote.starting",
        defaultValue: "Starting…",
        comment: "State of the phone remote, for a moment after it was switched on"
    )

    static let remoteReady = LocalizedStringResource(
        "app.settings.remote.ready",
        defaultValue: "Ready on your Wi-Fi",
        comment: "State of the phone remote: phones can use it"
    )

    static let remoteTrust = LocalizedStringResource(
        "app.settings.remote.trust",
        defaultValue: "The connection isn’t encrypted, so use it only on a Wi-Fi you trust.",
        comment: "Under the address of the phone remote"
    )

    static let remoteOffline = LocalizedStringResource(
        "app.settings.remote.offline",
        defaultValue: "This Mac isn’t on a network",
        comment: "State of the phone remote: no Wi-Fi and no cable"
    )

    static let remoteOfflineDetail = LocalizedStringResource(
        "app.settings.remote.offline.detail",
        defaultValue: "Phones find it again as soon as it is.",
        comment: "Under “This Mac isn’t on a network”"
    )

    static let remotePortTakenDetail = LocalizedStringResource(
        "app.settings.remote.portTaken.detail",
        defaultValue: "Is a second copy of MacAMP open? It tries again by itself every few seconds.",
        comment: "Under “Another app is in the way”"
    )

    static let remotePortTaken = LocalizedStringResource(
        "app.settings.remote.portTaken",
        defaultValue: "Another app is in the way",
        comment: "State of the phone remote: its port on this Mac is taken"
    )

    static let remoteFailed = LocalizedStringResource(
        "app.settings.remote.failed",
        defaultValue: "The phone remote can’t start",
        comment: "State of the phone remote: it failed for a reason MacAMP doesn’t know"
    )

    static let remoteFailedDetail = LocalizedStringResource(
        "app.settings.remote.failed.detail",
        defaultValue: "MacAMP tries again by itself every few seconds.",
        comment: "Under “The phone remote can’t start”"
    )

    static let copyAddress = LocalizedStringResource(
        "app.settings.remote.copy",
        defaultValue: "Copy address",
        comment: "Key beside the address of the phone remote"
    )

    static let addressCopied = LocalizedStringResource(
        "app.settings.remote.copied",
        defaultValue: "Address copied",
        comment: "Toast"
    )

    static let phones = LocalizedStringResource(
        "app.settings.remote.phones",
        defaultValue: "Phones",
        comment: "Setting row: the phones that may use the phone remote"
    )

    static let phonesDetail = LocalizedStringResource(
        "app.settings.remote.phones.detail",
        defaultValue: """
        They control the music and add songs to playlists. They can’t delete anything or open these settings.
        """,
        comment: "What the phones may do"
    )

    static let phonesOff = LocalizedStringResource(
        "app.settings.remote.phones.off",
        defaultValue: "Switch on “Control MacAMP from a phone” first.",
        comment: "In place of the phones while the setting above is off; the quoted words are its name"
    )

    static let addPhone = LocalizedStringResource(
        "app.settings.remote.addPhone",
        defaultValue: "Add a phone",
        comment: "Key under the phones, and title of the window it opens"
    )

    static let phoneConnected = LocalizedStringResource(
        "app.settings.remote.phone.connected",
        defaultValue: "Connected now",
        comment: "Under a phone that has the page open"
    )

    static let phoneAndroid = LocalizedStringResource(
        "app.settings.remote.phone.android",
        defaultValue: "Android phone",
        comment: "Kind of device in the list of phones; the name of its browser follows"
    )

    static let phoneWindows = LocalizedStringResource(
        "app.settings.remote.phone.windows",
        defaultValue: "Windows computer",
        comment: "Kind of device in the list of phones; the name of its browser follows"
    )

    static let phoneLinux = LocalizedStringResource(
        "app.settings.remote.phone.linux",
        defaultValue: "Linux computer",
        comment: "Kind of device in the list of phones; the name of its browser follows"
    )

    static let phoneOther = LocalizedStringResource(
        "app.settings.remote.phone.other",
        defaultValue: "Another device",
        comment: "Kind of device in the list of phones when MacAMP can’t tell"
    )

    static let keepAwake = LocalizedStringResource(
        "app.settings.remote.awake",
        defaultValue: "Keep this Mac awake",
        comment: "Setting of the phone remote"
    )

    static let keepAwakeDetail = LocalizedStringResource(
        "app.settings.remote.awake.detail",
        defaultValue: "While music plays or a phone is connected.",
        comment: "When the Mac is kept awake for the phone remote"
    )

    static let awayFromHome = LocalizedStringResource(
        "app.settings.remote.away",
        defaultValue: "Use it away from home",
        comment: "Setting of the phone remote"
    )

    static let awayFromHomeDetail = LocalizedStringResource(
        "app.settings.remote.away.detail",
        defaultValue: """
        Through Tailscale, a separate app for private, encrypted connections. It has to be on this Mac and on the phone.
        """,
        comment: "How the phone remote works from elsewhere. Tailscale is a product name"
    )

    static let awayFromHomeWords = LocalizedStringResource(
        "app.settings.remote.away.words",
        defaultValue: "tailscale, vpn, internet",
        comment: "Extra words the setting is found by, separated by commas"
    )

    static let awayNotRunning = LocalizedStringResource(
        "app.settings.remote.away.notRunning",
        defaultValue: "Tailscale isn’t connected on this Mac. Open it there first.",
        comment: "Notice under the setting while it is on"
    )

    static let addPhoneMessage = LocalizedStringResource(
        "app.settings.remote.add.message",
        defaultValue: "The phone has to be on the same Wi-Fi as this Mac.",
        comment: "Under the title “Add a phone”"
    )

    static let addPhoneAway = LocalizedStringResource(
        "app.settings.remote.add.message.away",
        defaultValue: "Tailscale has to be connected on the phone.",
        comment: "Under the title “Add a phone”, for use away from home"
    )

    static let phonePlace = LocalizedStringResource(
        "app.settings.remote.add.place",
        defaultValue: "Where the phone will be used",
        comment: "For VoiceOver: the choice between “At home” and “Away from home”"
    )

    static let phoneAtHome = LocalizedStringResource(
        "app.settings.remote.add.home",
        defaultValue: "At home",
        comment: "Choice in the window “Add a phone”"
    )

    static let phoneAway = LocalizedStringResource(
        "app.settings.remote.add.away",
        defaultValue: "Away from home",
        comment: "Choice in the window “Add a phone”"
    )

    static let pointCamera = LocalizedStringResource(
        "app.settings.remote.add.camera",
        defaultValue: "Point its camera at the picture",
        comment: "Heading beside a QR code"
    )

    static let pointCameraDetail = LocalizedStringResource(
        "app.settings.remote.add.camera.detail",
        defaultValue: "The page opens and connects by itself.",
        comment: "Under “Point its camera at the picture”"
    )

    static let phonePicture = LocalizedStringResource(
        "app.settings.remote.add.picture",
        defaultValue: "QR code for the camera of the phone",
        comment: "For VoiceOver"
    )

    static let typeIt = LocalizedStringResource(
        "app.settings.remote.add.type",
        defaultValue: "Or type it in",
        comment: "Heading over an address and a code"
    )

    static let typeAddress = LocalizedStringResource(
        "app.settings.remote.add.address",
        defaultValue: "Open this address in the phone’s browser:",
        comment: "An address follows"
    )

    static let typeCode = LocalizedStringResource(
        "app.settings.remote.add.code",
        defaultValue: "Then type this code:",
        comment: "Six digits follow"
    )

    static let waitingForPhone = LocalizedStringResource(
        "app.settings.remote.add.waiting",
        defaultValue: "Waiting for a phone. The code works while this window is open, for 5 minutes.",
        comment: "At the foot of the window “Add a phone”"
    )

    static let codeIsOver = LocalizedStringResource(
        "app.settings.remote.add.over",
        defaultValue: "The 5 minutes are over. “New code” makes another one.",
        comment: "At the foot of the window “Add a phone”. The quoted words are a key beside it"
    )

    static let codeIsBlocked = LocalizedStringResource(
        "app.settings.remote.add.blocked",
        defaultValue: "Someone typed five wrong codes. “New code” makes another one.",
        comment: "At the foot of the window “Add a phone”. The quoted words are a key beside it"
    )

    static let newCode = LocalizedStringResource(
        "app.settings.remote.add.new",
        defaultValue: "New code",
        comment: "Key in the window “Add a phone”"
    )

    static func phoneLastUsed(_ when: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.settings.remote.phone.lastUsed",
            defaultValue: "Last used \(when)",
            comment: "Under a phone; the value says when, such as “yesterday” or “3 hours ago”"
        )
    }

    static func removePhone(_ name: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.settings.remote.phone.remove",
            defaultValue: "Remove \(name)",
            comment: "The bin beside a phone; the value is its name, such as “iPhone, Safari”"
        )
    }

    static func phoneRemoved(_ name: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.settings.remote.phone.removed",
            defaultValue: "\(name) can’t connect any more",
            comment: "Toast; the value is the name of a phone"
        )
    }

    static func phoneAdded(_ name: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.settings.remote.phone.added",
            defaultValue: "\(name) can now control MacAMP",
            comment: "Toast; the value is the name of a phone"
        )
    }

    static func otherAddress(_ address: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.settings.remote.add.otherAddress",
            defaultValue: "If it doesn’t open, try \(address)",
            comment: "Under the address with the Mac’s name; the value is one of numbers"
        )
    }

    static func codeDigits(_ digits: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.settings.remote.add.code.digits",
            defaultValue: "Code \(digits)",
            comment: "For VoiceOver: the six digits, with spaces between them"
        )
    }
}
