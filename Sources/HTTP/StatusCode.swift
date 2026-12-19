// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// An HTTP status code (`status-code` in RFC 9110), a value from 100 through 999.
///
/// ```swift
/// let ok = try StatusCode(200)
/// ok == .ok          // true
/// ok.isSuccess       // true
/// ok.canonicalReason // "OK"
/// ```
public struct StatusCode: Sendable, Hashable, Comparable, CustomStringConvertible {
    /// The numeric code.
    public let code: UInt16

    private init(unchecked code: UInt16) { self.code = code }

    /// Creates a status code from a number from 100 through 999.
    public init(_ code: UInt16) throws(HTTPError) {
        guard (100...999).contains(code) else { throw .invalidStatusCode }
        self.code = code
    }

    /// Parses exactly three ASCII digits, the first of which is not `0`.
    public init(bytes: some Collection<UInt8>) throws(HTTPError) {
        guard bytes.count == 3 else { throw .invalidStatusCode }
        var value: UInt16 = 0
        for (index, byte) in bytes.enumerated() {
            let digit = byte &- UInt8(ascii: "0")
            guard digit <= 9, index != 0 || digit != 0 else { throw .invalidStatusCode }
            value = value * 10 + UInt16(digit)
        }
        self.code = value
    }

    /// Parses exactly three ASCII digits, the first of which is not `0`.
    public init(_ string: String) throws(HTTPError) {
        try self.init(bytes: string.utf8)
    }

    /// The code as three ASCII digits, such as `"404"`.
    public var string: String { String(code) }

    /// The reason phrase registered for this code, if it has one.
    public var canonicalReason: String? { Self.reasons[code] }

    /// `true` for 1xx codes.
    public var isInformational: Bool { (100..<200).contains(code) }
    /// `true` for 2xx codes.
    public var isSuccess: Bool { (200..<300).contains(code) }
    /// `true` for 3xx codes.
    public var isRedirection: Bool { (300..<400).contains(code) }
    /// `true` for 4xx codes.
    public var isClientError: Bool { (400..<500).contains(code) }
    /// `true` for 5xx codes.
    public var isServerError: Bool { (500..<600).contains(code) }

    /// The code followed by its reason phrase, such as `"404 Not Found"`.
    public var description: String { "\(code) \(canonicalReason ?? "<unknown status code>")" }

    public static func < (lhs: StatusCode, rhs: StatusCode) -> Bool { lhs.code < rhs.code }

    public static func == (lhs: StatusCode, rhs: UInt16) -> Bool { lhs.code == rhs }
    public static func == (lhs: UInt16, rhs: StatusCode) -> Bool { lhs == rhs.code }

    /// 100 Continue
    public static let `continue` = StatusCode(unchecked: 100)
    /// 101 Switching Protocols
    public static let switchingProtocols = StatusCode(unchecked: 101)
    /// 102 Processing
    public static let processing = StatusCode(unchecked: 102)
    /// 103 Early Hints
    public static let earlyHints = StatusCode(unchecked: 103)
    /// 200 OK
    public static let ok = StatusCode(unchecked: 200)
    /// 201 Created
    public static let created = StatusCode(unchecked: 201)
    /// 202 Accepted
    public static let accepted = StatusCode(unchecked: 202)
    /// 203 Non Authoritative Information
    public static let nonAuthoritativeInformation = StatusCode(unchecked: 203)
    /// 204 No Content
    public static let noContent = StatusCode(unchecked: 204)
    /// 205 Reset Content
    public static let resetContent = StatusCode(unchecked: 205)
    /// 206 Partial Content
    public static let partialContent = StatusCode(unchecked: 206)
    /// 207 Multi-Status
    public static let multiStatus = StatusCode(unchecked: 207)
    /// 208 Already Reported
    public static let alreadyReported = StatusCode(unchecked: 208)
    /// 226 IM Used
    public static let imUsed = StatusCode(unchecked: 226)
    /// 300 Multiple Choices
    public static let multipleChoices = StatusCode(unchecked: 300)
    /// 301 Moved Permanently
    public static let movedPermanently = StatusCode(unchecked: 301)
    /// 302 Found
    public static let found = StatusCode(unchecked: 302)
    /// 303 See Other
    public static let seeOther = StatusCode(unchecked: 303)
    /// 304 Not Modified
    public static let notModified = StatusCode(unchecked: 304)
    /// 305 Use Proxy
    public static let useProxy = StatusCode(unchecked: 305)
    /// 307 Temporary Redirect
    public static let temporaryRedirect = StatusCode(unchecked: 307)
    /// 308 Permanent Redirect
    public static let permanentRedirect = StatusCode(unchecked: 308)
    /// 400 Bad Request
    public static let badRequest = StatusCode(unchecked: 400)
    /// 401 Unauthorized
    public static let unauthorized = StatusCode(unchecked: 401)
    /// 402 Payment Required
    public static let paymentRequired = StatusCode(unchecked: 402)
    /// 403 Forbidden
    public static let forbidden = StatusCode(unchecked: 403)
    /// 404 Not Found
    public static let notFound = StatusCode(unchecked: 404)
    /// 405 Method Not Allowed
    public static let methodNotAllowed = StatusCode(unchecked: 405)
    /// 406 Not Acceptable
    public static let notAcceptable = StatusCode(unchecked: 406)
    /// 407 Proxy Authentication Required
    public static let proxyAuthenticationRequired = StatusCode(unchecked: 407)
    /// 408 Request Timeout
    public static let requestTimeout = StatusCode(unchecked: 408)
    /// 409 Conflict
    public static let conflict = StatusCode(unchecked: 409)
    /// 410 Gone
    public static let gone = StatusCode(unchecked: 410)
    /// 411 Length Required
    public static let lengthRequired = StatusCode(unchecked: 411)
    /// 412 Precondition Failed
    public static let preconditionFailed = StatusCode(unchecked: 412)
    /// 413 Payload Too Large
    public static let payloadTooLarge = StatusCode(unchecked: 413)
    /// 414 URI Too Long
    public static let uriTooLong = StatusCode(unchecked: 414)
    /// 415 Unsupported Media Type
    public static let unsupportedMediaType = StatusCode(unchecked: 415)
    /// 416 Range Not Satisfiable
    public static let rangeNotSatisfiable = StatusCode(unchecked: 416)
    /// 417 Expectation Failed
    public static let expectationFailed = StatusCode(unchecked: 417)
    /// 418 I'm a teapot
    public static let imATeapot = StatusCode(unchecked: 418)
    /// 421 Misdirected Request
    public static let misdirectedRequest = StatusCode(unchecked: 421)
    /// 422 Unprocessable Entity
    public static let unprocessableEntity = StatusCode(unchecked: 422)
    /// 423 Locked
    public static let locked = StatusCode(unchecked: 423)
    /// 424 Failed Dependency
    public static let failedDependency = StatusCode(unchecked: 424)
    /// 425 Too Early
    public static let tooEarly = StatusCode(unchecked: 425)
    /// 426 Upgrade Required
    public static let upgradeRequired = StatusCode(unchecked: 426)
    /// 428 Precondition Required
    public static let preconditionRequired = StatusCode(unchecked: 428)
    /// 429 Too Many Requests
    public static let tooManyRequests = StatusCode(unchecked: 429)
    /// 431 Request Header Fields Too Large
    public static let requestHeaderFieldsTooLarge = StatusCode(unchecked: 431)
    /// 451 Unavailable For Legal Reasons
    public static let unavailableForLegalReasons = StatusCode(unchecked: 451)
    /// 500 Internal Server Error
    public static let internalServerError = StatusCode(unchecked: 500)
    /// 501 Not Implemented
    public static let notImplemented = StatusCode(unchecked: 501)
    /// 502 Bad Gateway
    public static let badGateway = StatusCode(unchecked: 502)
    /// 503 Service Unavailable
    public static let serviceUnavailable = StatusCode(unchecked: 503)
    /// 504 Gateway Timeout
    public static let gatewayTimeout = StatusCode(unchecked: 504)
    /// 505 HTTP Version Not Supported
    public static let httpVersionNotSupported = StatusCode(unchecked: 505)
    /// 506 Variant Also Negotiates
    public static let variantAlsoNegotiates = StatusCode(unchecked: 506)
    /// 507 Insufficient Storage
    public static let insufficientStorage = StatusCode(unchecked: 507)
    /// 508 Loop Detected
    public static let loopDetected = StatusCode(unchecked: 508)
    /// 510 Not Extended
    public static let notExtended = StatusCode(unchecked: 510)
    /// 511 Network Authentication Required
    public static let networkAuthenticationRequired = StatusCode(unchecked: 511)

    static let reasons: [UInt16: String] = [
        100: "Continue",
        101: "Switching Protocols",
        102: "Processing",
        103: "Early Hints",
        200: "OK",
        201: "Created",
        202: "Accepted",
        203: "Non Authoritative Information",
        204: "No Content",
        205: "Reset Content",
        206: "Partial Content",
        207: "Multi-Status",
        208: "Already Reported",
        226: "IM Used",
        300: "Multiple Choices",
        301: "Moved Permanently",
        302: "Found",
        303: "See Other",
        304: "Not Modified",
        305: "Use Proxy",
        307: "Temporary Redirect",
        308: "Permanent Redirect",
        400: "Bad Request",
        401: "Unauthorized",
        402: "Payment Required",
        403: "Forbidden",
        404: "Not Found",
        405: "Method Not Allowed",
        406: "Not Acceptable",
        407: "Proxy Authentication Required",
        408: "Request Timeout",
        409: "Conflict",
        410: "Gone",
        411: "Length Required",
        412: "Precondition Failed",
        413: "Payload Too Large",
        414: "URI Too Long",
        415: "Unsupported Media Type",
        416: "Range Not Satisfiable",
        417: "Expectation Failed",
        418: "I'm a teapot",
        421: "Misdirected Request",
        422: "Unprocessable Entity",
        423: "Locked",
        424: "Failed Dependency",
        425: "Too Early",
        426: "Upgrade Required",
        428: "Precondition Required",
        429: "Too Many Requests",
        431: "Request Header Fields Too Large",
        451: "Unavailable For Legal Reasons",
        500: "Internal Server Error",
        501: "Not Implemented",
        502: "Bad Gateway",
        503: "Service Unavailable",
        504: "Gateway Timeout",
        505: "HTTP Version Not Supported",
        506: "Variant Also Negotiates",
        507: "Insufficient Storage",
        508: "Loop Detected",
        510: "Not Extended",
        511: "Network Authentication Required",
    ]
}
