// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Testing
@testable import HTTP

/// The byte-scanning `host`, `port` and `portString` (0.1.1) agree with the
/// string-splitting versions they replaced.
@Suite("Authority host and port scan")
struct AuthorityScanTests {
    static func oldHost(_ raw: String) -> String {
        let hostPort = raw.split(separator: "@", omittingEmptySubsequences: false).last.map(String.init) ?? raw
        if hostPort.utf8.first == UInt8(ascii: "[") {
            let close = hostPort.firstIndex(of: "]")!
            return String(hostPort[...close])
        }
        return String(hostPort.split(separator: ":", omittingEmptySubsequences: false).first ?? "")
    }

    static func oldPortString(_ raw: String) -> String? {
        guard let colon = raw.lastIndex(of: ":") else { return nil }
        let text = String(raw[raw.index(after: colon)...])
        return UInt16(text) != nil ? text : nil
    }

    @Test(arguments: [
        "example.com", "example.com:80", "example.com:8080", "user@example.com", "user:pass@example.com:443",
        "[::1]", "[::1]:3000", "u@[2001:db8::1]:65535", "h:65536", "h:", "h:+80", "h:0", "h:00080", "a@b@c:1",
        "127.0.0.1:99999", "host:12a", "[fe80::1%25eth0]:9",
    ])
    func matchesOld(raw: String) throws {
        let authority = try URI.Authority(raw)
        #expect(authority.host == Self.oldHost(raw))
        #expect(authority.portString == Self.oldPortString(raw))
        #expect(authority.port == Self.oldPortString(raw).flatMap { UInt16($0) })
    }
}
