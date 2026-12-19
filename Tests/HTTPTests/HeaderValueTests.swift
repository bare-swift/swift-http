// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

// Ports http 1.6.0 src/header/value.rs tests.

import Testing
import HTTP

@Suite struct HeaderValueTests {
    @Test func fromIntegers() {
        #expect(HeaderValue(UInt16(55)) == "55")
        #expect(HeaderValue(UInt16.max) == String(UInt16.max))
        #expect(HeaderValue(Int16(55)) == "55")
        #expect(HeaderValue(Int16.max) == String(Int16.max))
        #expect(HeaderValue(UInt32.max) == String(UInt32.max))
        #expect(HeaderValue(Int32.max) == String(Int32.max))
        #expect(HeaderValue(UInt64.max) == String(UInt64.max))
        #expect(HeaderValue(Int64.max) == String(Int64.max))
        #expect(HeaderValue(UInt.max) == String(UInt.max))
        #expect(HeaderValue(Int.max) == String(Int.max))
    }

    @Test func canInsertHeaderNameAsHeaderValue() throws {
        var map = HeaderMap<HeaderValue>()
        map.insert(HeaderValue(.secWebsocketProtocol), for: .upgrade)
        map.insert(HeaderValue(try HeaderName("hello-world")), for: .accept)
        #expect(map[.upgrade] == (try HeaderValue(bytes: Array("sec-websocket-protocol".utf8))))
        #expect(map[.accept] == (try HeaderValue(bytes: Array("hello-world".utf8))))
    }

    @Test func convertsFromHeaderName() throws {
        #expect(HeaderValue(.upgrade) == (try HeaderValue(bytes: Array("upgrade".utf8))))
    }

    @Test func tryFrom() {
        #expect(throws: HTTPError.invalidHeaderValue) { try HeaderValue(bytes: [127]) }
    }

    @Test func stringConstructorsRejectNonASCII() {
        #expect(throws: HTTPError.invalidHeaderValue) { try HeaderValue("hello \u{e9}") }
    }

    @Test func byteConstructorsAllowOpaqueBytesButRejectDel() {
        #expect((try? HeaderValue(bytes: Array("hello".utf8) + [0xFF])) != nil)
        #expect(throws: HTTPError.invalidHeaderValue) { try HeaderValue(bytes: Array("hello".utf8) + [0x7F]) }
    }

    @Test func opaqueBytesDoNotDecodeAsString() throws {
        let value = try HeaderValue(bytes: Array("hello".utf8) + [0xFF])
        #expect(throws: HTTPError.headerValueNotVisibleASCII) { try value.string() }
        #expect(try HeaderValue("hello").string() == "hello")
    }

    @Test func stringAndByteConstructorsAllowHorizontalTab() {
        #expect((try? HeaderValue("hello\tworld")) != nil)
        #expect((try? HeaderValue(bytes: Array("hello\tworld".utf8))) != nil)
        _ = HeaderValue(static: "hello\tworld")
    }

    @Test func staticConstructorRejectsNonASCII() async {
        await #expect(processExitsWith: .failure) { _ = HeaderValue(static: "hello \u{e9}") }
    }

    @Test func debug() throws {
        let cases = [
            ("hello", "\"hello\""),
            ("hello \"world\"", "\"hello \\\"world\\\"\""),
            ("\u{7FFF}hello", "\"\\xe7\\xbf\\xbfhello\""),
        ]
        for (value, expected) in cases {
            let parsed = try HeaderValue(bytes: Array(value.utf8))
            #expect(parsed.debugDescription == expected)
        }
        var sensitive = HeaderValue(static: "password")
        sensitive.isSensitive = true
        #expect(sensitive.debugDescription == "Sensitive")
        #expect(sensitive == HeaderValue(static: "password"))
    }
}
