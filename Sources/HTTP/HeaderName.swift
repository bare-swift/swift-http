// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// An HTTP header field name.
///
/// Names are case-insensitive on the wire, so a `HeaderName` always stores
/// its lower-case form. `HeaderName("Content-Type")` and `.contentType`
/// are equal.
public struct HeaderName: Sendable, Hashable, Comparable, CustomStringConvertible {
    /// The longest name accepted, in bytes.
    public static let maxLength = (1 << 16) - 1

    /// The lower-case name.
    public let rawValue: String

    init(unchecked rawValue: String) { self.rawValue = rawValue }

    /// Parses a name, lower-casing it. Throws `HTTPError.invalidHeaderName`
    /// for an empty or over-long name, or a byte that is not a `tchar`.
    public init(bytes: some Collection<UInt8>) throws(HTTPError) {
        guard (1...Self.maxLength).contains(bytes.count) else { throw .invalidHeaderName }
        var lowered: [UInt8] = []
        lowered.reserveCapacity(bytes.count)
        for byte in bytes {
            guard Token.isTchar(byte) else { throw .invalidHeaderName }
            lowered.append(byte >= 0x41 && byte <= 0x5A ? byte | 0x20 : byte)
        }
        self.rawValue = String(decoding: lowered, as: UTF8.self)
    }

    /// Parses a name, lower-casing it.
    public init(_ string: String) throws(HTTPError) {
        try self.init(bytes: string.utf8)
    }

    /// Parses a name that must already be lower case, as HTTP/2 and HTTP/3
    /// require. Upper-case letters are rejected rather than folded.
    public init(lowercase bytes: some Collection<UInt8>) throws(HTTPError) {
        guard (1...Self.maxLength).contains(bytes.count),
              bytes.allSatisfy({ Token.isTchar($0) && !($0 >= 0x41 && $0 <= 0x5A) })
        else { throw .invalidHeaderName }
        self.rawValue = String(decoding: bytes, as: UTF8.self)
    }

    /// Creates a name from a literal known to be valid and lower case.
    ///
    /// Traps if `name` is empty, too long, not lower case, or not a token.
    /// Use it for constants; use ``init(_:)-(String)`` for input.
    public init(static name: StaticString) {
        let bytes = name.withUTF8Buffer { Array($0) }
        guard let parsed = try? HeaderName(lowercase: bytes) else {
            preconditionFailure("HeaderName(static:) with invalid name")
        }
        self = parsed
    }

    /// The name's bytes.
    public var bytes: [UInt8] { Array(rawValue.utf8) }

    public var description: String { rawValue }

    public static func < (lhs: HeaderName, rhs: HeaderName) -> Bool { lhs.rawValue < rhs.rawValue }

    /// Compares with a string case-insensitively.
    public static func == (lhs: HeaderName, rhs: String) -> Bool {
        lhs.rawValue.utf8.elementsEqual(rhs.utf8.lazy.map { $0 >= 0x41 && $0 <= 0x5A ? $0 | 0x20 : $0 })
    }
    public static func == (lhs: String, rhs: HeaderName) -> Bool { rhs == lhs }
    public static func != (lhs: HeaderName, rhs: String) -> Bool { !(lhs == rhs) }
    public static func != (lhs: String, rhs: HeaderName) -> Bool { !(rhs == lhs) }

    /// `accept`
    public static let accept = HeaderName(unchecked: "accept")
    /// `accept-charset`
    public static let acceptCharset = HeaderName(unchecked: "accept-charset")
    /// `accept-encoding`
    public static let acceptEncoding = HeaderName(unchecked: "accept-encoding")
    /// `accept-language`
    public static let acceptLanguage = HeaderName(unchecked: "accept-language")
    /// `accept-ranges`
    public static let acceptRanges = HeaderName(unchecked: "accept-ranges")
    /// `access-control-allow-credentials`
    public static let accessControlAllowCredentials = HeaderName(unchecked: "access-control-allow-credentials")
    /// `access-control-allow-headers`
    public static let accessControlAllowHeaders = HeaderName(unchecked: "access-control-allow-headers")
    /// `access-control-allow-methods`
    public static let accessControlAllowMethods = HeaderName(unchecked: "access-control-allow-methods")
    /// `access-control-allow-origin`
    public static let accessControlAllowOrigin = HeaderName(unchecked: "access-control-allow-origin")
    /// `access-control-expose-headers`
    public static let accessControlExposeHeaders = HeaderName(unchecked: "access-control-expose-headers")
    /// `access-control-max-age`
    public static let accessControlMaxAge = HeaderName(unchecked: "access-control-max-age")
    /// `access-control-request-headers`
    public static let accessControlRequestHeaders = HeaderName(unchecked: "access-control-request-headers")
    /// `access-control-request-method`
    public static let accessControlRequestMethod = HeaderName(unchecked: "access-control-request-method")
    /// `age`
    public static let age = HeaderName(unchecked: "age")
    /// `allow`
    public static let allow = HeaderName(unchecked: "allow")
    /// `alt-svc`
    public static let altSvc = HeaderName(unchecked: "alt-svc")
    /// `authorization`
    public static let authorization = HeaderName(unchecked: "authorization")
    /// `cache-control`
    public static let cacheControl = HeaderName(unchecked: "cache-control")
    /// `cache-status`
    public static let cacheStatus = HeaderName(unchecked: "cache-status")
    /// `cdn-cache-control`
    public static let cdnCacheControl = HeaderName(unchecked: "cdn-cache-control")
    /// `connection`
    public static let connection = HeaderName(unchecked: "connection")
    /// `content-disposition`
    public static let contentDisposition = HeaderName(unchecked: "content-disposition")
    /// `content-encoding`
    public static let contentEncoding = HeaderName(unchecked: "content-encoding")
    /// `content-language`
    public static let contentLanguage = HeaderName(unchecked: "content-language")
    /// `content-length`
    public static let contentLength = HeaderName(unchecked: "content-length")
    /// `content-location`
    public static let contentLocation = HeaderName(unchecked: "content-location")
    /// `content-range`
    public static let contentRange = HeaderName(unchecked: "content-range")
    /// `content-security-policy`
    public static let contentSecurityPolicy = HeaderName(unchecked: "content-security-policy")
    /// `content-security-policy-report-only`
    public static let contentSecurityPolicyReportOnly = HeaderName(unchecked: "content-security-policy-report-only")
    /// `content-type`
    public static let contentType = HeaderName(unchecked: "content-type")
    /// `cookie`
    public static let cookie = HeaderName(unchecked: "cookie")
    /// `dnt`
    public static let dnt = HeaderName(unchecked: "dnt")
    /// `date`
    public static let date = HeaderName(unchecked: "date")
    /// `etag`
    public static let etag = HeaderName(unchecked: "etag")
    /// `expect`
    public static let expect = HeaderName(unchecked: "expect")
    /// `expires`
    public static let expires = HeaderName(unchecked: "expires")
    /// `forwarded`
    public static let forwarded = HeaderName(unchecked: "forwarded")
    /// `from`
    public static let from = HeaderName(unchecked: "from")
    /// `host`
    public static let host = HeaderName(unchecked: "host")
    /// `if-match`
    public static let ifMatch = HeaderName(unchecked: "if-match")
    /// `if-modified-since`
    public static let ifModifiedSince = HeaderName(unchecked: "if-modified-since")
    /// `if-none-match`
    public static let ifNoneMatch = HeaderName(unchecked: "if-none-match")
    /// `if-range`
    public static let ifRange = HeaderName(unchecked: "if-range")
    /// `if-unmodified-since`
    public static let ifUnmodifiedSince = HeaderName(unchecked: "if-unmodified-since")
    /// `last-modified`
    public static let lastModified = HeaderName(unchecked: "last-modified")
    /// `link`
    public static let link = HeaderName(unchecked: "link")
    /// `location`
    public static let location = HeaderName(unchecked: "location")
    /// `max-forwards`
    public static let maxForwards = HeaderName(unchecked: "max-forwards")
    /// `origin`
    public static let origin = HeaderName(unchecked: "origin")
    /// `pragma`
    public static let pragma = HeaderName(unchecked: "pragma")
    /// `proxy-authenticate`
    public static let proxyAuthenticate = HeaderName(unchecked: "proxy-authenticate")
    /// `proxy-authorization`
    public static let proxyAuthorization = HeaderName(unchecked: "proxy-authorization")
    /// `public-key-pins`
    public static let publicKeyPins = HeaderName(unchecked: "public-key-pins")
    /// `public-key-pins-report-only`
    public static let publicKeyPinsReportOnly = HeaderName(unchecked: "public-key-pins-report-only")
    /// `range`
    public static let range = HeaderName(unchecked: "range")
    /// `referer`
    public static let referer = HeaderName(unchecked: "referer")
    /// `referrer-policy`
    public static let referrerPolicy = HeaderName(unchecked: "referrer-policy")
    /// `refresh`
    public static let refresh = HeaderName(unchecked: "refresh")
    /// `retry-after`
    public static let retryAfter = HeaderName(unchecked: "retry-after")
    /// `sec-websocket-accept`
    public static let secWebsocketAccept = HeaderName(unchecked: "sec-websocket-accept")
    /// `sec-websocket-extensions`
    public static let secWebsocketExtensions = HeaderName(unchecked: "sec-websocket-extensions")
    /// `sec-websocket-key`
    public static let secWebsocketKey = HeaderName(unchecked: "sec-websocket-key")
    /// `sec-websocket-protocol`
    public static let secWebsocketProtocol = HeaderName(unchecked: "sec-websocket-protocol")
    /// `sec-websocket-version`
    public static let secWebsocketVersion = HeaderName(unchecked: "sec-websocket-version")
    /// `server`
    public static let server = HeaderName(unchecked: "server")
    /// `set-cookie`
    public static let setCookie = HeaderName(unchecked: "set-cookie")
    /// `strict-transport-security`
    public static let strictTransportSecurity = HeaderName(unchecked: "strict-transport-security")
    /// `te`
    public static let te = HeaderName(unchecked: "te")
    /// `trailer`
    public static let trailer = HeaderName(unchecked: "trailer")
    /// `transfer-encoding`
    public static let transferEncoding = HeaderName(unchecked: "transfer-encoding")
    /// `user-agent`
    public static let userAgent = HeaderName(unchecked: "user-agent")
    /// `upgrade`
    public static let upgrade = HeaderName(unchecked: "upgrade")
    /// `upgrade-insecure-requests`
    public static let upgradeInsecureRequests = HeaderName(unchecked: "upgrade-insecure-requests")
    /// `vary`
    public static let vary = HeaderName(unchecked: "vary")
    /// `via`
    public static let via = HeaderName(unchecked: "via")
    /// `warning`
    public static let warning = HeaderName(unchecked: "warning")
    /// `www-authenticate`
    public static let wwwAuthenticate = HeaderName(unchecked: "www-authenticate")
    /// `x-content-type-options`
    public static let xContentTypeOptions = HeaderName(unchecked: "x-content-type-options")
    /// `x-dns-prefetch-control`
    public static let xDnsPrefetchControl = HeaderName(unchecked: "x-dns-prefetch-control")
    /// `x-frame-options`
    public static let xFrameOptions = HeaderName(unchecked: "x-frame-options")
    /// `x-xss-protection`
    public static let xXssProtection = HeaderName(unchecked: "x-xss-protection")
}
