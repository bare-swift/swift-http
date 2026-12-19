// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// An HTTP request method (`method` in RFC 9110).
///
/// The standard methods are constants such as `Method.get`. Any other
/// `token` is accepted as an extension method and kept with its case.
public struct Method: Sendable, Hashable, Comparable, CustomStringConvertible {
    /// The method token, such as `"GET"`.
    public let rawValue: String

    private init(unchecked rawValue: String) { self.rawValue = rawValue }

    public static let get = Method(unchecked: "GET")
    public static let post = Method(unchecked: "POST")
    public static let put = Method(unchecked: "PUT")
    public static let delete = Method(unchecked: "DELETE")
    public static let head = Method(unchecked: "HEAD")
    public static let options = Method(unchecked: "OPTIONS")
    public static let connect = Method(unchecked: "CONNECT")
    public static let patch = Method(unchecked: "PATCH")
    public static let trace = Method(unchecked: "TRACE")
    public static let query = Method(unchecked: "QUERY")

    /// Parses a method token. Throws `HTTPError.invalidMethod` for an empty
    /// token or a byte that is not a `tchar`.
    public init(bytes: some Collection<UInt8>) throws(HTTPError) {
        guard !bytes.isEmpty, bytes.allSatisfy(Token.isTchar) else { throw .invalidMethod }
        self.rawValue = String(decoding: bytes, as: UTF8.self)
    }

    /// Parses a method token.
    public init(_ string: String) throws(HTTPError) {
        try self.init(bytes: string.utf8)
    }

    /// `true` for methods RFC 9110 defines as safe: GET, HEAD, OPTIONS, TRACE, and QUERY.
    public var isSafe: Bool {
        self == .get || self == .head || self == .options || self == .trace || self == .query
    }

    /// `true` for safe methods, PUT, and DELETE.
    public var isIdempotent: Bool { self == .put || self == .delete || isSafe }

    public var description: String { rawValue }

    public static func < (lhs: Method, rhs: Method) -> Bool { lhs.rawValue < rhs.rawValue }
    public static func == (lhs: Method, rhs: String) -> Bool { lhs.rawValue == rhs }
    public static func == (lhs: String, rhs: Method) -> Bool { lhs == rhs.rawValue }
    public static func != (lhs: Method, rhs: String) -> Bool { !(lhs == rhs) }
    public static func != (lhs: String, rhs: Method) -> Bool { !(rhs == lhs) }
}

enum Token {
    /// `tchar` from RFC 9110 section 5.6.2.
    static func isTchar(_ byte: UInt8) -> Bool {
        switch byte {
        case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"),
             UInt8(ascii: "0")...UInt8(ascii: "9"):
            true
        case UInt8(ascii: "!"), UInt8(ascii: "#"), UInt8(ascii: "$"), UInt8(ascii: "%"), UInt8(ascii: "&"),
             UInt8(ascii: "'"), UInt8(ascii: "*"), UInt8(ascii: "+"), UInt8(ascii: "-"), UInt8(ascii: "."),
             UInt8(ascii: "^"), UInt8(ascii: "_"), UInt8(ascii: "`"), UInt8(ascii: "|"), UInt8(ascii: "~"):
            true
        default:
            false
        }
    }
}
