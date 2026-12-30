// RemotePage — the files the page is made of, from the app's own `Remote` folder.
import CryptoKit
import Foundation

/// A fixed list, so there is no path anybody could ask for but these.
enum RemotePage {
    struct File {
        let name: String
        let folder: String
        let type: String
    }

    private static let files: [String: File] = {
        let page = [
            ("index.html", "text/html; charset=utf-8"),
            ("remote.css", "text/css; charset=utf-8"),
            ("remote.js", "text/javascript; charset=utf-8"),
            ("parts.js", "text/javascript; charset=utf-8"),
            ("link.js", "text/javascript; charset=utf-8"),
            ("icon.png", "image/png"),
            ("neon.jpg", "image/jpeg"),
            ("day.jpg", "image/jpeg"),
            ("tube.jpg", "image/jpeg"),
            ("amplifier.webp", "image/webp"),
        ].map { File(name: $0.0, folder: "Remote", type: $0.1) }
        let fonts = ["Play-Regular.ttf", "Play-Bold.ttf", "JosefinSans.ttf"]
            .map { File(name: $0, folder: "Fonts", type: "font/ttf") }
        return Dictionary(uniqueKeysWithValues: (page + fonts).map { ("/\($0.name)", $0) })
    }()

    static func file(at path: String) -> File? {
        files[path == "/" ? "/index.html" : path]
    }

    static func read(_ file: File, bundle: Bundle = .main) async -> Data? {
        guard let folder = bundle.resourceURL?.appendingPathComponent(file.folder, isDirectory: true) else {
            return nil
        }
        return await Task.detached { try? Data(contentsOf: folder.appendingPathComponent(file.name)) }.value
    }

    /// Changes with what is in the file, so a phone keeps the ones it has and never shows an
    /// old one, whatever the version says.
    static func mark(of data: Data) -> String {
        "\"" + SHA256.hash(data: data).prefix(12).map { String(format: "%02x", $0) }.joined() + "\""
    }

    static let version: String = {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "0"
        let build = info?["CFBundleVersion"] as? String ?? "0"
        return "\(version) (\(build))"
    }()

    /// Lets a phone keep the page on its home screen like an app.
    static let manifest = """
    {"name":"MacAMP","short_name":"MacAMP","display":"standalone","start_url":"/","scope":"/",\
    "background_color":"#060310","theme_color":"#060310",\
    "icons":[{"src":"/icon.png","sizes":"256x256","type":"image/png"}]}
    """
}
