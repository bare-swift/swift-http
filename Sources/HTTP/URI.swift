// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// A request target, as an HTTP request line or `:path` carries it.
///
/// This is the `http` crate's strict URI type, not a general RFC 3986
/// parser. It accepts the four request-target forms of RFC 9112:
///
/// - origin form: `/path?query`
/// - absolute form: `https://example.com/path?query`
/// - authority form: `example.com:443`
/// - asterisk form: `*`
///
/// A fragment (`#…`) is accepted and dropped. Scheme and authority compare
/// case-insensitively; path and query compare exactly.
public struct URI: Sendable, Hashable, CustomStringConvertible {
    /// The longest URI accepted, in bytes.
    public static let maxLength = Int(UInt16.max) - 1

    let schemeStorage: Scheme?
    let authorityStorage: Authority?
    let pathAndQueryStorage: PathAndQuery

    init(scheme: Scheme?, authority: Authority?, pathAndQuery: PathAndQuery) {
        self.schemeStorage = scheme
        self.authorityStorage = authority
        self.pathAndQueryStorage = pathAndQuery
    }

    /// The URI `/`.
    public init() {
        self.init(scheme: nil, authority: nil, pathAndQuery: .slash)
    }

    /// Parses a request target.
    public init(_ string: String) throws(HTTPError) {
        try self.init(bytes: Array(string.utf8))
    }

    /// Parses a request target.
    public init(bytes: [UInt8]) throws(HTTPError) {
        guard bytes.count <= Self.maxLength else { throw .invalidURI(.tooLong) }
        switch bytes.count {
        case 0:
            throw .invalidURI(.empty)
        case 1 where bytes[0] == UInt8(ascii: "/"):
            self.init(scheme: nil, authority: nil, pathAndQuery: .slash)
            return
        case 1 where bytes[0] == UInt8(ascii: "*"):
            self.init(scheme: nil, authority: nil, pathAndQuery: .star)
            return
        case 1:
            self.init(scheme: nil, authority: try Authority(bytes: bytes), pathAndQuery: .empty)
            return
        default:
            break
        }
        if bytes[0] == UInt8(ascii: "/") {
            self.init(scheme: nil, authority: nil, pathAndQuery: try PathAndQuery(bytes: bytes[...]))
            return
        }
        try self.init(parsingFull: bytes)
    }

    /// Parses a literal known to be valid. Traps otherwise.
    public init(static string: StaticString) {
        let bytes = string.withUTF8Buffer { Array($0) }
        do {
            try self.init(bytes: bytes)
        } catch {
            preconditionFailure("static str is not valid URI: \(error)")
        }
    }

    /// Joins parts. A scheme needs both an authority and a path; an
    /// authority with a path needs a scheme.
    public init(parts: Parts) throws(HTTPError) {
        if parts.scheme != nil {
            guard parts.authority != nil else { throw .invalidURIParts(.authorityMissing) }
            guard parts.pathAndQuery != nil else { throw .invalidURIParts(.pathAndQueryMissing) }
        } else if parts.authority != nil && parts.pathAndQuery != nil {
            throw .invalidURIParts(.schemeMissing)
        }
        self.init(scheme: parts.scheme, authority: parts.authority, pathAndQuery: parts.pathAndQuery ?? .empty)
    }

    /// Builds a URI from text parts, as the Rust crate's `uri::Builder`
    /// does. An empty `pathAndQuery` means "no path".
    public init(scheme: String? = nil, authority: String? = nil, pathAndQuery: String? = nil) throws(HTTPError) {
        var parts = Parts()
        if let scheme { parts.scheme = try Scheme(scheme) }
        if let authority { parts.authority = try Authority(authority) }
        if let pathAndQuery {
            parts.pathAndQuery = pathAndQuery.isEmpty ? .empty : try PathAndQuery(pathAndQuery)
        }
        try self.init(parts: parts)
    }

    /// A URI in authority form.
    public init(_ authority: Authority) {
        self.init(scheme: nil, authority: authority, pathAndQuery: .empty)
    }

    /// A URI in origin form.
    public init(_ pathAndQuery: PathAndQuery) {
        self.init(scheme: nil, authority: nil, pathAndQuery: pathAndQuery)
    }

    private init(parsingFull bytes: [UInt8]) throws(HTTPError) {
        var rest = bytes[...]
        var scheme: Scheme?
        switch try Scheme.prefix(of: rest) {
        case .none:
            break
        case .http:
            scheme = .http
            rest = rest.dropFirst(7)
        case .https:
            scheme = .https
            rest = rest.dropFirst(8)
        case .other(let length):
            scheme = Scheme(unchecked: String(decoding: rest.prefix(length), as: UTF8.self))
            rest = rest.dropFirst(length + 3)
        }
        let authorityEnd = try Authority.parse(rest)
        guard let scheme else {
            guard authorityEnd == rest.count else { throw .invalidURI(.invalidFormat) }
            self.init(scheme: nil, authority: Authority(unchecked: rest), pathAndQuery: .empty)
            return
        }
        guard authorityEnd > 0 else { throw .invalidURI(.invalidFormat) }
        let authority = Authority(unchecked: rest.prefix(authorityEnd))
        rest = rest.dropFirst(authorityEnd)
        let pathAndQuery = rest.isEmpty ? PathAndQuery.slash : try PathAndQuery(bytes: rest)
        self.init(scheme: scheme, authority: authority, pathAndQuery: pathAndQuery)
    }

    // MARK: Components

    /// The scheme, for an absolute-form URI.
    public var scheme: Scheme? { schemeStorage }

    /// The authority, for an absolute-form or authority-form URI.
    public var authority: Authority? { authorityStorage }

    /// The host, without user info or port.
    public var host: String? { authority?.host }

    /// The port, if the authority has one.
    public var port: UInt16? { authority?.port }

    /// The path and query, unless this is an authority-form URI.
    public var pathAndQuery: PathAndQuery? {
        scheme != nil || authority == nil ? pathAndQueryStorage : nil
    }

    /// The path: `/` for an absolute-form URI without one, empty for an
    /// authority-form URI.
    public var path: String { hasPath ? pathAndQueryStorage.path : "" }

    /// The query, without the `?`.
    public var query: String? { pathAndQueryStorage.query }

    /// The URI split into its parts.
    public var parts: Parts {
        Parts(scheme: scheme, authority: authority, pathAndQuery: hasPath ? pathAndQueryStorage : nil)
    }

    private var hasPath: Bool { !pathAndQueryStorage.data.isEmpty || scheme != nil }

    public var description: String {
        var out = ""
        if let scheme { out += scheme.rawValue + "://" }
        if let authority { out += authority.rawValue }
        if authority == nil || path != "*" { out += path }
        if let query { out += "?" + query }
        return out
    }

    public static func == (lhs: URI, rhs: URI) -> Bool {
        lhs.scheme == rhs.scheme && lhs.authority == rhs.authority
            && lhs.path == rhs.path && lhs.query == rhs.query
    }

    public func hash(into hasher: inout Hasher) {
        if let scheme { hasher.combine(scheme); hasher.combine(0xFF as UInt8) }
        if let authority { hasher.combine(authority) }
        hasher.combine(path)
        if let query { hasher.combine(UInt8(ascii: "?")); hasher.combine(query) }
    }

    /// Compares with a string the way the Rust crate does: scheme and
    /// authority case-insensitively, a missing `/` path after an authority
    /// allowed, and anything from `#` on ignored.
    public static func == (lhs: URI, rhs: String) -> Bool {
        var other = Array(rhs.utf8)[...]
        var absolute = false
        if let scheme = lhs.scheme {
            let s = Array(scheme.rawValue.utf8)
            absolute = true
            guard other.count >= s.count + 3, ASCII.equalsIgnoringCase(s[...], other.prefix(s.count)) else {
                return false
            }
            other = other.dropFirst(s.count)
            guard other.prefix(3).elementsEqual("://".utf8) else { return false }
            other = other.dropFirst(3)
        }
        if let authority = lhs.authority {
            let a = authority.data
            absolute = true
            guard other.count >= a.count, ASCII.equalsIgnoringCase(a[...], other.prefix(a.count)) else {
                return false
            }
            other = other.dropFirst(a.count)
        }
        let path = Array(lhs.path.utf8)
        if other.count < path.count || !other.prefix(path.count).elementsEqual(path) {
            guard absolute && path == [UInt8(ascii: "/")] else { return false }
        } else {
            other = other.dropFirst(path.count)
        }
        if let query = lhs.query {
            if other.isEmpty { return query.isEmpty }
            guard other.first == UInt8(ascii: "?") else { return false }
            other = other.dropFirst()
            let q = Array(query.utf8)
            guard other.count >= q.count, other.prefix(q.count).elementsEqual(q) else { return false }
            other = other.dropFirst(q.count)
        }
        return other.isEmpty || other.first == UInt8(ascii: "#")
    }

    public static func == (lhs: String, rhs: URI) -> Bool { rhs == lhs }
    public static func != (lhs: URI, rhs: String) -> Bool { !(lhs == rhs) }
    public static func != (lhs: String, rhs: URI) -> Bool { !(rhs == lhs) }
}

extension URI {
    /// The components of a ``URI``.
    public struct Parts: Sendable, Hashable {
        public var scheme: Scheme?
        public var authority: Authority?
        public var pathAndQuery: PathAndQuery?

        public init(scheme: Scheme? = nil, authority: Authority? = nil, pathAndQuery: PathAndQuery? = nil) {
            self.scheme = scheme
            self.authority = authority
            self.pathAndQuery = pathAndQuery
        }
    }

    /// A URI scheme. `http` and `https` are normalised to lower case; other
    /// schemes keep their case but compare case-insensitively.
    public struct Scheme: Sendable, Hashable, CustomStringConvertible {
        public static let maxLength = 64
        public static let http = Scheme(unchecked: "http")
        public static let https = Scheme(unchecked: "https")

        /// The scheme as written (or lower case for `http` and `https`).
        public let rawValue: String

        init(unchecked rawValue: String) { self.rawValue = rawValue }

        /// Parses a scheme on its own, without `://`.
        public init(_ string: String) throws(HTTPError) {
            let bytes = Array(string.utf8)
            if ASCII.equalsIgnoringCase(bytes[...], "http".utf8) { self = .http; return }
            if ASCII.equalsIgnoringCase(bytes[...], "https".utf8) { self = .https; return }
            guard bytes.count <= Self.maxLength else { throw .invalidURI(.schemeTooLong) }
            guard bytes.allSatisfy({ Self.isSchemeChar($0) && $0 != UInt8(ascii: ":") }) else {
                throw .invalidURI(.invalidScheme)
            }
            self.rawValue = string
        }

        public var description: String { rawValue }

        public static func == (lhs: Scheme, rhs: Scheme) -> Bool {
            ASCII.equalsIgnoringCase(Array(lhs.rawValue.utf8)[...], rhs.rawValue.utf8)
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(rawValue.utf8.count)
            for byte in rawValue.utf8 { hasher.combine(ASCII.lower(byte)) }
        }

        public static func == (lhs: Scheme, rhs: String) -> Bool {
            ASCII.equalsIgnoringCase(Array(lhs.rawValue.utf8)[...], rhs.utf8)
        }

        enum Prefix { case none, http, https, other(Int) }

        /// Finds `scheme://` at the start of `bytes`.
        static func prefix(of bytes: ArraySlice<UInt8>) throws(HTTPError) -> Prefix {
            if bytes.count >= 7, ASCII.equalsIgnoringCase(bytes.prefix(7), "http://".utf8) { return .http }
            if bytes.count >= 8, ASCII.equalsIgnoringCase(bytes.prefix(8), "https://".utf8) { return .https }
            guard bytes.count > 3 else { return .none }
            for (i, byte) in bytes.enumerated() {
                guard isSchemeChar(byte) else { break }
                if byte == UInt8(ascii: ":") {
                    let start = bytes.startIndex + i + 1
                    guard bytes.count >= i + 3, bytes[start..<start + 2].elementsEqual("//".utf8) else { break }
                    guard i <= maxLength else { throw .invalidURI(.schemeTooLong) }
                    return .other(i)
                }
            }
            return .none
        }

        static func isSchemeChar(_ byte: UInt8) -> Bool {
            switch byte {
            case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"),
                 UInt8(ascii: "0")...UInt8(ascii: "9"),
                 UInt8(ascii: "+"), UInt8(ascii: "-"), UInt8(ascii: "."), UInt8(ascii: ":"), UInt8(ascii: "~"):
                true
            default:
                false
            }
        }
    }

    /// The authority: optional `userinfo@`, host, optional `:port`.
    /// Compares case-insensitively.
    public struct Authority: Sendable, Hashable, Comparable, CustomStringConvertible {
        let data: [UInt8]

        init(unchecked data: some Collection<UInt8>) { self.data = Array(data) }

        /// Parses an authority. The whole string must be an authority.
        public init(_ string: String) throws(HTTPError) {
            try self.init(bytes: Array(string.utf8))
        }

        /// Parses an authority. The whole input must be an authority.
        public init(bytes: [UInt8]) throws(HTTPError) {
            guard !bytes.isEmpty else { throw .invalidURI(.empty) }
            let end = try Self.parse(bytes[...])
            guard end == bytes.count else { throw .invalidURI(.invalidUriChar) }
            self.data = bytes
        }

        /// Parses a literal known to be valid. Traps otherwise.
        public init(static string: StaticString) {
            let bytes = string.withUTF8Buffer { Array($0) }
            guard (try? Self.parse(bytes[...])) == bytes.count else {
                preconditionFailure("static str is not valid authority")
            }
            self.data = bytes
        }

        /// The authority as written.
        public var rawValue: String { String(decoding: data, as: UTF8.self) }

        /// The host: an IP literal keeps its brackets.
        public var host: String {
            // Scans the bytes: this runs for every request a client sends.
            var start = data.startIndex
            if let at = data.lastIndex(of: UInt8(ascii: "@")) { start = at + 1 }
            let hostPort = data[start...]
            if hostPort.first == UInt8(ascii: "[") {
                let close = hostPort.firstIndex(of: UInt8(ascii: "]"))!
                return String(decoding: hostPort[...close], as: UTF8.self)
            }
            let end = hostPort.firstIndex(of: UInt8(ascii: ":")) ?? hostPort.endIndex
            return String(decoding: hostPort[..<end], as: UTF8.self)
        }

        /// The text after the last `:`, if it is a valid port number.
        public var portString: String? {
            guard let digits = portDigits else { return nil }
            return String(decoding: digits, as: UTF8.self)
        }

        /// The port, if the authority has one.
        public var port: UInt16? {
            guard let digits = portDigits else { return nil }
            var value: UInt16 = 0
            for d in digits where d != UInt8(ascii: "+") { value = value * 10 + UInt16(d - UInt8(ascii: "0")) }
            return value
        }

        /// The bytes after the last `:`, when they parse as a `UInt16` (as
        /// `UInt16(String)` would: optional `+`, then 1 or more digits, no overflow).
        private var portDigits: ArraySlice<UInt8>? {
            guard let colon = data.lastIndex(of: UInt8(ascii: ":")) else { return nil }
            let text = data[(colon + 1)...]
            let digits = text.first == UInt8(ascii: "+") ? text.dropFirst() : text
            guard !digits.isEmpty else { return nil }
            var value = 0
            for d in digits {
                guard d >= UInt8(ascii: "0"), d <= UInt8(ascii: "9") else { return nil }
                value = value * 10 + Int(d - UInt8(ascii: "0"))
                if value > Int(UInt16.max) { return nil }
            }
            return text
        }

        public var description: String { rawValue }

        public static func == (lhs: Authority, rhs: Authority) -> Bool {
            ASCII.equalsIgnoringCase(lhs.data[...], rhs.data)
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(data.count)
            for byte in data { hasher.combine(ASCII.lower(byte)) }
        }

        public static func < (lhs: Authority, rhs: Authority) -> Bool {
            lhs.data.lazy.map(ASCII.lower).lexicographicallyPrecedes(rhs.data.lazy.map(ASCII.lower))
        }

        public static func == (lhs: Authority, rhs: String) -> Bool {
            ASCII.equalsIgnoringCase(lhs.data[...], rhs.utf8)
        }

        public static func == (lhs: String, rhs: Authority) -> Bool { rhs == lhs }
        public static func != (lhs: Authority, rhs: String) -> Bool { !(lhs == rhs) }
        public static func != (lhs: String, rhs: Authority) -> Bool { !(rhs == lhs) }
        public static func < (lhs: Authority, rhs: String) -> Bool {
            lhs.data.lazy.map(ASCII.lower).lexicographicallyPrecedes(rhs.utf8.lazy.map(ASCII.lower))
        }
        public static func < (lhs: String, rhs: Authority) -> Bool {
            lhs.utf8.lazy.map(ASCII.lower).lexicographicallyPrecedes(rhs.data.lazy.map(ASCII.lower))
        }
        public static func > (lhs: Authority, rhs: String) -> Bool { rhs < lhs }
        public static func > (lhs: String, rhs: Authority) -> Bool { rhs < lhs }

        /// Returns where the authority at the start of `bytes` ends.
        static func parse(_ bytes: ArraySlice<UInt8>) throws(HTTPError) -> Int {
            guard !bytes.isEmpty else { throw .invalidURI(.empty) }
            var colons = 0
            var startBracket = false
            var endBracket = false
            var hasPercent = false
            var end = bytes.count
            var atSign = bytes.count
            for (i, byte) in bytes.enumerated() {
                switch byte {
                case UInt8(ascii: "/"), UInt8(ascii: "?"), UInt8(ascii: "#"):
                    end = i
                case UInt8(ascii: ":"):
                    guard colons < 8 else { throw .invalidURI(.invalidAuthority) }
                    colons += 1
                case UInt8(ascii: "["):
                    guard !hasPercent, !startBracket else { throw .invalidURI(.invalidAuthority) }
                    startBracket = true
                case UInt8(ascii: "]"):
                    guard startBracket, !endBracket else { throw .invalidURI(.invalidAuthority) }
                    endBracket = true
                    colons = 0
                    hasPercent = false
                case UInt8(ascii: "@"):
                    atSign = i
                    colons = 0
                    hasPercent = false
                case UInt8(ascii: "%"):
                    hasPercent = true
                default:
                    guard URIChars.isURIChar(byte) else { throw .invalidURI(.invalidUriChar) }
                }
                if end != bytes.count { break }
            }
            guard startBracket == endBracket else { throw .invalidURI(.invalidAuthority) }
            guard colons <= 1 else { throw .invalidURI(.invalidAuthority) }
            guard !(end > 0 && atSign == end - 1) else { throw .invalidURI(.invalidAuthority) }
            guard !hasPercent else { throw .invalidURI(.invalidAuthority) }
            return end
        }
    }

    /// The path and query of a URI. A fragment is dropped.
    public struct PathAndQuery: Sendable, Hashable, Comparable, CustomStringConvertible {
        let data: [UInt8]
        /// The offset of `?`, if there is a query.
        let queryStart: Int?

        static let empty = PathAndQuery(data: [], queryStart: nil)
        static let slash = PathAndQuery(data: [UInt8(ascii: "/")], queryStart: nil)
        static let star = PathAndQuery(data: [UInt8(ascii: "*")], queryStart: nil)

        init(data: [UInt8], queryStart: Int?) {
            self.data = data
            self.queryStart = queryStart
        }

        /// Parses a path with an optional query and fragment. It must start
        /// with `/`, `?` or `#`, or be exactly `*`.
        public init(_ string: String) throws(HTTPError) {
            try self.init(bytes: Array(string.utf8)[...])
        }

        /// Parses a path with an optional query and fragment.
        public init(bytes: ArraySlice<UInt8>) throws(HTTPError) {
            let scan = try Self.scan(bytes)
            let kept = bytes.prefix(scan.fragment ?? bytes.count)
            if scan.maybeNotUTF8 {
                guard String(validating: kept, as: UTF8.self) != nil else { throw .invalidURI(.invalidUriChar) }
            }
            self.init(data: Array(kept), queryStart: scan.query)
        }

        /// Parses a literal known to be valid, without a fragment. Traps otherwise.
        public init(static string: StaticString) {
            let bytes = string.withUTF8Buffer { Array($0) }
            guard let scan = try? Self.scan(bytes[...]), scan.fragment == nil, !scan.maybeNotUTF8 else {
                preconditionFailure("static str is not valid path")
            }
            self.init(data: bytes, queryStart: scan.query)
        }

        /// The path; `/` if empty.
        public var path: String {
            let bytes = data.prefix(queryStart ?? data.count)
            return bytes.isEmpty ? "/" : String(decoding: bytes, as: UTF8.self)
        }

        /// The query, without the `?`.
        public var query: String? {
            queryStart.map { String(decoding: data[($0 + 1)...], as: UTF8.self) }
        }

        /// The path and query as stored; `/` if empty.
        public var rawValue: String { data.isEmpty ? "/" : String(decoding: data, as: UTF8.self) }

        public var description: String {
            guard let first = data.first else { return "/" }
            let text = String(decoding: data, as: UTF8.self)
            return first == UInt8(ascii: "/") || first == UInt8(ascii: "*") ? text : "/" + text
        }

        public static func == (lhs: PathAndQuery, rhs: PathAndQuery) -> Bool { lhs.data == rhs.data }
        public func hash(into hasher: inout Hasher) { hasher.combine(data) }
        public static func == (lhs: PathAndQuery, rhs: String) -> Bool { lhs.rawValue == rhs }
        public static func == (lhs: String, rhs: PathAndQuery) -> Bool { rhs == lhs }
        public static func != (lhs: PathAndQuery, rhs: String) -> Bool { !(lhs == rhs) }
        public static func != (lhs: String, rhs: PathAndQuery) -> Bool { !(rhs == lhs) }
        public static func < (lhs: PathAndQuery, rhs: PathAndQuery) -> Bool {
            lhs.data.lexicographicallyPrecedes(rhs.data)
        }
        public static func < (lhs: PathAndQuery, rhs: String) -> Bool {
            lhs.rawValue.utf8.lexicographicallyPrecedes(rhs.utf8)
        }
        public static func < (lhs: String, rhs: PathAndQuery) -> Bool {
            lhs.utf8.lexicographicallyPrecedes(rhs.rawValue.utf8)
        }
        public static func > (lhs: PathAndQuery, rhs: String) -> Bool { rhs < lhs }
        public static func > (lhs: String, rhs: PathAndQuery) -> Bool { rhs < lhs }

        struct Scan { var query: Int?; var fragment: Int?; var maybeNotUTF8: Bool }

        static func scan(_ bytes: ArraySlice<UInt8>) throws(HTTPError) -> Scan {
            guard !bytes.isEmpty else { throw .invalidURI(.empty) }
            guard bytes.count <= URI.maxLength else { throw .invalidURI(.tooLong) }
            var result = Scan(query: nil, fragment: nil, maybeNotUTF8: false)
            if bytes.count == 1 && bytes.first == UInt8(ascii: "*") { return result }
            guard let first = bytes.first, first == UInt8(ascii: "/") || first == UInt8(ascii: "?")
                || first == UInt8(ascii: "#")
            else { throw .invalidURI(.pathDoesNotStartWithSlash) }
            var inQuery = false
            for (i, byte) in bytes.enumerated() {
                if byte == UInt8(ascii: "#") { result.fragment = i; break }
                if byte >= 0x80 { result.maybeNotUTF8 = true; continue }
                if !inQuery && byte == UInt8(ascii: "?") {
                    result.query = i
                    inQuery = true
                    continue
                }
                guard inQuery ? URIChars.isQueryByte(byte) : URIChars.isPathByte(byte) else {
                    throw .invalidURI(.invalidUriChar)
                }
            }
            return result
        }
    }
}

enum URIChars {
    /// The crate's `URI_CHARS` table: bytes allowed anywhere in a URI.
    static func isURIChar(_ byte: UInt8) -> Bool {
        switch byte {
        case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"),
             UInt8(ascii: "0")...UInt8(ascii: "9"):
            true
        case UInt8(ascii: "!"), UInt8(ascii: "#"), UInt8(ascii: "$"), UInt8(ascii: "&"), UInt8(ascii: "'"),
             UInt8(ascii: "("), UInt8(ascii: ")"), UInt8(ascii: "*"), UInt8(ascii: "+"), UInt8(ascii: ","),
             UInt8(ascii: "-"), UInt8(ascii: "."), UInt8(ascii: "/"), UInt8(ascii: ":"), UInt8(ascii: ";"),
             UInt8(ascii: "="), UInt8(ascii: "?"), UInt8(ascii: "@"), UInt8(ascii: "["), UInt8(ascii: "]"),
             UInt8(ascii: "_"), UInt8(ascii: "~"):
            true
        default:
            false
        }
    }

    /// WHATWG path-state bytes, plus `"`, `{` and `}` for parity with clients.
    static func isPathByte(_ byte: UInt8) -> Bool {
        switch byte {
        case 0x21, 0x24...0x3B, 0x3D, 0x40...0x5F, 0x61...0x7A, 0x7C, 0x7E: true
        case UInt8(ascii: "\""), UInt8(ascii: "{"), UInt8(ascii: "}"): true
        default: false
        }
    }

    /// WHATWG query-state bytes.
    static func isQueryByte(_ byte: UInt8) -> Bool {
        switch byte {
        case 0x21, 0x24...0x3B, 0x3D, 0x3F...0x7E: true
        default: false
        }
    }
}

enum ASCII {
    static func lower(_ byte: UInt8) -> UInt8 { byte >= 0x41 && byte <= 0x5A ? byte | 0x20 : byte }

    static func equalsIgnoringCase(_ lhs: ArraySlice<UInt8>, _ rhs: some Collection<UInt8>) -> Bool {
        lhs.count == rhs.count && zip(lhs, rhs).allSatisfy { lower($0) == lower($1) }
    }
}
