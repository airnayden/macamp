// HTTPFraming — the HTTP/1.1 wire under the MCP server and the phone remote, hand-rolled and PURE.
//
// There is no `Network` import anywhere, which is what lets every framing rule below
// (partial reads, pipelining, the header ceiling, a refused chunked upload) be driven by an
// ordinary unit test instead of by opening a port.
//
// The subset is deliberately only what the two servers speak:
//
//   * REQUESTS are `Content-Length`-framed. A chunked request is REFUSED rather
//     than guessed at — no MCP client and no browser sends one here, and a decoder
//     written for a shape nobody exercises is a decoder that is wrong in the dark.
//   * RESPONSES are `Content-Length`-framed, except an SSE stream, which is
//     `Transfer-Encoding: chunked`. Chunked rather than body-until-EOF so the
//     connection survives the stream and a pipelining client is never punished
//     for reusing it.
import Foundation

/// A parsed request line plus headers plus body, as values.
///
/// `Equatable` because the whole point of this layer is that a test can state the
/// expected frame.
struct HTTPRequestHead: Equatable {
    var method: String
    /// The request target as written, query string included.
    var target: String
    var headers: [String: String]
    var body: Data

    /// The target without its query string.
    var path: String {
        target.split(separator: "?", maxSplits: 1).first.map(String.init) ?? target
    }

    func header(_ name: String) -> String? {
        headers.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value
    }
}

enum HTTPParseFailure: Error, Equatable {
    case malformedRequestLine
    case malformedHeader
    case headersTooLarge
    case bodyTooLarge
    case chunkedRequestUnsupported
}

/// Incremental HTTP/1.1 request framing over a byte stream that arrives in
/// arbitrary pieces.
///
/// `append` returns EVERY complete request the buffer now holds, so a single read
/// carrying two pipelined POSTs yields two — dropping the second (the naive
/// "parse one frame per read" shape) loses a request with no error anywhere.
struct HTTPRequestParser {
    /// A ceiling on the head, not on the request: a peer that never sends the
    /// blank line would otherwise grow this buffer without bound.
    static let maximumHeaderBytes = 16 * 1024
    /// Every body is a small JSON message. A megabyte is orders of magnitude past the
    /// largest one either server can provoke.
    static let maximumBodyBytes = 1024 * 1024

    private static let headerTerminator = Data("\r\n\r\n".utf8)

    private var buffer = Data()

    mutating func append(_ bytes: Data) throws -> [HTTPRequestHead] {
        buffer.append(bytes)
        var parsed: [HTTPRequestHead] = []
        while let head = try parseOne() {
            parsed.append(head)
        }
        return parsed
    }

    private mutating func parseOne() throws -> HTTPRequestHead? {
        guard let terminator = buffer.firstRange(of: Self.headerTerminator) else {
            guard buffer.count <= Self.maximumHeaderBytes else { throw HTTPParseFailure.headersTooLarge }
            return nil
        }
        let headBytes = buffer[buffer.startIndex ..< terminator.lowerBound]
        guard headBytes.count <= Self.maximumHeaderBytes else { throw HTTPParseFailure.headersTooLarge }

        var head = try Self.parseHead(headBytes)
        guard head.headers.first(where: { $0.key.lowercased() == "transfer-encoding" }) == nil else {
            throw HTTPParseFailure.chunkedRequestUnsupported
        }
        let length = try Self.contentLength(head.headers)

        let bodyStart = terminator.upperBound
        guard buffer.distance(from: bodyStart, to: buffer.endIndex) >= length else { return nil }
        let bodyEnd = buffer.index(bodyStart, offsetBy: length)
        head.body = Data(buffer[bodyStart ..< bodyEnd])
        buffer.removeSubrange(buffer.startIndex ..< bodyEnd)
        return head
    }

    private static func contentLength(_ headers: [String: String]) throws -> Int {
        guard let raw = headers.first(where: { $0.key.lowercased() == "content-length" })?.value else { return 0 }
        guard let length = Int(raw.trimmingCharacters(in: .whitespaces)), length >= 0 else {
            throw HTTPParseFailure.malformedHeader
        }
        guard length <= maximumBodyBytes else { throw HTTPParseFailure.bodyTooLarge }
        return length
    }

    /// The request line and headers only. `body` is EMPTY and invalid until the
    /// caller fills it from the bytes after the terminator.
    private static func parseHead(_ bytes: some DataProtocol) throws -> HTTPRequestHead {
        guard let text = String(bytes: bytes, encoding: .utf8) else { throw HTTPParseFailure.malformedRequestLine }
        var lines = text.components(separatedBy: "\r\n")
        guard !lines.isEmpty else { throw HTTPParseFailure.malformedRequestLine }

        let requestLine = lines.removeFirst().split(separator: " ", omittingEmptySubsequences: true)
        guard requestLine.count >= 3, requestLine[2].hasPrefix("HTTP/") else {
            throw HTTPParseFailure.malformedRequestLine
        }

        var headers: [String: String] = [:]
        for line in lines where !line.isEmpty {
            guard let separator = line.firstIndex(of: ":") else { throw HTTPParseFailure.malformedHeader }
            let name = String(line[line.startIndex ..< separator]).trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { throw HTTPParseFailure.malformedHeader }
            headers[name] = String(line[line.index(after: separator)...]).trimmingCharacters(in: .whitespaces)
        }
        return HTTPRequestHead(
            method: String(requestLine[0]),
            target: String(requestLine[1]),
            headers: headers,
            body: Data()
        )
    }
}

/// Puts a response onto the wire.
enum HTTPResponseWriter {
    /// The head plus the whole body, for every response that knows its length.
    static func framed(status: Int, headers: [String: String], body: Data?) -> Data {
        var response = head(
            status: status,
            headers: headers.merging(["Content-Length": String(body?.count ?? 0)]) { _, new in new }
        )
        if let body { response.append(body) }
        return response
    }

    /// The head of a `Transfer-Encoding: chunked` response. Every subsequent
    /// ``chunk(_:)`` is one frame; ``terminator`` ends the body and frees the
    /// connection for the next request.
    static func chunkedHead(status: Int, headers: [String: String]) -> Data {
        var merged = headers
        merged.removeValue(forKey: "Content-Length")
        merged["Transfer-Encoding"] = "chunked"
        return head(status: status, headers: merged)
    }

    static func chunk(_ payload: Data) -> Data {
        guard !payload.isEmpty else { return Data() }
        var framed = Data(String(format: "%llx\r\n", UInt64(payload.count)).utf8)
        framed.append(payload)
        framed.append(Data("\r\n".utf8))
        return framed
    }

    static var terminator: Data {
        Data("0\r\n\r\n".utf8)
    }

    private static func head(status: Int, headers: [String: String]) -> Data {
        var text = "HTTP/1.1 \(status) \(reason(status))\r\n"
        var merged = headers
        merged["Connection"] = headers["Connection"] ?? "keep-alive"
        for name in merged.keys.sorted() {
            text += "\(name): \(merged[name] ?? "")\r\n"
        }
        text += "\r\n"
        return Data(text.utf8)
    }

    /// Only the codes these servers can actually emit. An unlisted one still frames
    /// correctly — the reason phrase is advisory, and no client parses it.
    private static let reasonPhrases: [Int: String] = [
        200: "OK",
        202: "Accepted",
        304: "Not Modified",
        400: "Bad Request",
        401: "Unauthorized",
        403: "Forbidden",
        404: "Not Found",
        405: "Method Not Allowed",
        406: "Not Acceptable",
        409: "Conflict",
        410: "Gone",
        413: "Content Too Large",
        415: "Unsupported Media Type",
        421: "Misdirected Request",
        429: "Too Many Requests",
        431: "Request Header Fields Too Large",
        500: "Internal Server Error",
    ]

    private static func reason(_ status: Int) -> String {
        reasonPhrases[status] ?? "Error"
    }
}

extension HTTPParseFailure {
    /// The status this refusal is answered with before the connection is dropped.
    var status: Int {
        switch self {
        case .headersTooLarge: 431
        case .bodyTooLarge: 413
        case .malformedRequestLine, .malformedHeader, .chunkedRequestUnsupported: 400
        }
    }
}
