// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes

/// An HTTP header field value.
///
/// A value is a sequence of bytes. Constructed from a `String`, it must be
/// visible ASCII, space or horizontal tab. Constructed from bytes, it may
/// also contain opaque bytes of 0x80 and above, which RFC 9110 allows but
/// which ``string()`` refuses to decode. Control bytes and DEL are always
/// rejected.
///
/// Mark a value ``isSensitive`` (for example, an `Authorization` value) to
/// keep it out of ``debugDescription``.
public struct HeaderValue: Sendable, Hashable, Comparable, CustomStringConvertible, CustomDebugStringConvertible {
    /// The raw bytes.
    public let bytes: Bytes

    /// Whether the value holds a secret that must not appear in logs.
    /// Equality and hashing ignore this flag.
    public var isSensitive: Bool = false

    init(unchecked bytes: Bytes) { self.bytes = bytes }

    /// Creates a value from a string of visible ASCII, space and tab.
    public init(_ string: String) throws(HTTPError) {
        guard string.utf8.allSatisfy(Self.isVisibleASCII) else { throw .invalidHeaderValue }
        self.bytes = Bytes(string.utf8)
    }

    /// Creates a value from bytes. Opaque bytes of 0x80 and above are allowed.
    @inlinable
    public init(bytes: some Sequence<UInt8>) throws(HTTPError) {
        // ContiguousArray's initializer specializes here; Bytes' generic one
        // would copy through witness tables (every parsed header value).
        let bytes = Bytes(ContiguousArray(bytes))
        guard bytes.allSatisfy(Self.isValidOrOpaque) else { throw .invalidHeaderValue }
        self.bytes = bytes
    }

    /// Creates a value from a literal known to be valid.
    ///
    /// Traps if `value` contains a byte that ``init(_:)-(String)`` rejects.
    public init(static value: StaticString) {
        let bytes = value.withUTF8Buffer { Bytes($0) }
        guard bytes.allSatisfy(Self.isVisibleASCII) else {
            preconditionFailure("HeaderValue(static:) with invalid bytes")
        }
        self.bytes = bytes
    }

    /// Creates a value that holds a header name, such as for `Upgrade` or `Vary`.
    public init(_ name: HeaderName) {
        self.bytes = Bytes(name.rawValue.utf8)
    }

    /// Creates a value that holds the decimal form of an integer.
    public init(_ number: some BinaryInteger) {
        self.bytes = Bytes(String(number).utf8)
    }

    /// The value as a string. Throws `HTTPError.headerValueNotVisibleASCII`
    /// if it contains opaque bytes.
    public func string() throws(HTTPError) -> String {
        guard bytes.allSatisfy(Self.isVisibleASCII) else { throw .headerValueNotVisibleASCII }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// The number of bytes.
    public var count: Int { bytes.count }

    /// `true` for an empty value.
    public var isEmpty: Bool { bytes.isEmpty }

    /// The value decoded as UTF-8, with invalid bytes replaced.
    public var description: String { String(decoding: bytes, as: UTF8.self) }

    /// A quoted, escaped form for logs, or `Sensitive` if ``isSensitive`` is set.
    public var debugDescription: String {
        if isSensitive { return "Sensitive" }
        var out = "\""
        for byte in bytes {
            if byte == UInt8(ascii: "\"") {
                out += "\\\""
            } else if Self.isVisibleASCII(byte) {
                out.unicodeScalars.append(Unicode.Scalar(byte))
            } else {
                out += "\\x" + String(byte, radix: 16)
            }
        }
        return out + "\""
    }

    public static func == (lhs: HeaderValue, rhs: HeaderValue) -> Bool { lhs.bytes == rhs.bytes }
    public func hash(into hasher: inout Hasher) { hasher.combine(bytes) }
    public static func < (lhs: HeaderValue, rhs: HeaderValue) -> Bool {
        lhs.bytes.lexicographicallyPrecedes(rhs.bytes)
    }
    public static func == (lhs: HeaderValue, rhs: String) -> Bool { lhs.bytes.elementsEqual(rhs.utf8) }
    public static func == (lhs: String, rhs: HeaderValue) -> Bool { rhs == lhs }
    public static func != (lhs: HeaderValue, rhs: String) -> Bool { !(lhs == rhs) }
    public static func != (lhs: String, rhs: HeaderValue) -> Bool { !(rhs == lhs) }
    public static func == (lhs: HeaderValue, rhs: [UInt8]) -> Bool { lhs.bytes.elementsEqual(rhs) }

    static func isVisibleASCII(_ byte: UInt8) -> Bool { (byte >= 32 && byte < 127) || byte == 9 }
    @usableFromInline
    static func isValidOrOpaque(_ byte: UInt8) -> Bool { (byte >= 32 && byte != 127) || byte == 9 }
}

extension Optional where Wrapped == HeaderValue {
    /// `true` when the value is present and its bytes equal `rhs`.
    public static func == (lhs: HeaderValue?, rhs: String) -> Bool {
        lhs.map { $0 == rhs } ?? false
    }

    /// `true` when the value is absent or its bytes differ from `rhs`.
    public static func != (lhs: HeaderValue?, rhs: String) -> Bool { !(lhs == rhs) }
}
