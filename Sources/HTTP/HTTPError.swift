// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// The errors thrown by this package.
///
/// This enum is not frozen: later minor releases may add cases, so a
/// `switch` over it needs a `default:` clause.
public enum HTTPError: Error, Sendable, Hashable, CustomStringConvertible {
    /// A method token contained a byte that is not a `tchar`, or was empty.
    case invalidMethod
    /// A status code was not in 100...999 or was not three digits.
    case invalidStatusCode
    /// A header name was empty, too long, or contained a byte that is not a `tchar`.
    case invalidHeaderName
    /// A header value contained a control byte other than horizontal tab.
    case invalidHeaderValue
    /// A header value is not visible ASCII, so it cannot be read as a `String`.
    case headerValueNotVisibleASCII
    /// A `HeaderMap` would exceed its maximum capacity.
    case maxSizeReached
    /// A URI could not be parsed.
    case invalidURI(URIErrorKind)
    /// `URI.Parts` could not form a valid URI.
    case invalidURIParts(URIErrorKind)

    public var description: String {
        switch self {
        case .invalidMethod: "invalid HTTP method"
        case .invalidStatusCode: "invalid status code"
        case .invalidHeaderName: "invalid HTTP header name"
        case .invalidHeaderValue: "failed to parse header value"
        case .headerValueNotVisibleASCII: "failed to convert header to a str"
        case .maxSizeReached: "max size reached"
        case .invalidURI(let kind), .invalidURIParts(let kind): kind.description
        }
    }
}

/// Why a URI failed to parse.
public enum URIErrorKind: Sendable, Hashable, CustomStringConvertible {
    case invalidUriChar
    case invalidScheme
    case invalidAuthority
    case invalidPort
    case invalidFormat
    case schemeMissing
    case authorityMissing
    case pathAndQueryMissing
    case tooLong
    case empty
    case schemeTooLong
    case pathDoesNotStartWithSlash

    public var description: String {
        switch self {
        case .invalidUriChar: "invalid uri character"
        case .invalidScheme: "invalid scheme"
        case .invalidAuthority: "invalid authority"
        case .invalidPort: "invalid port"
        case .invalidFormat: "invalid format"
        case .schemeMissing: "scheme missing"
        case .authorityMissing: "authority missing"
        case .pathAndQueryMissing: "path missing"
        case .tooLong: "uri too long"
        case .empty: "empty string"
        case .schemeTooLong: "scheme too long"
        case .pathDoesNotStartWithSlash: "path does not start with slash"
        }
    }
}
