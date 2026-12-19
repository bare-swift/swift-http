// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// An HTTP protocol version.
public enum Version: Sendable, Hashable, Comparable, CustomStringConvertible {
    case http09, http10, http11, http2, http3

    /// The version as it appears on the wire, such as `"HTTP/1.1"`.
    public var description: String {
        switch self {
        case .http09: "HTTP/0.9"
        case .http10: "HTTP/1.0"
        case .http11: "HTTP/1.1"
        case .http2: "HTTP/2.0"
        case .http3: "HTTP/3.0"
        }
    }
}
