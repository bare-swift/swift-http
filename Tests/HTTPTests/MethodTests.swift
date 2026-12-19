// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

// Ports http 1.6.0 src/method.rs tests.

import Testing
@testable import HTTP

@Suite struct MethodTests {
    @Test func methodEq() throws {
        #expect(Method.get == Method.get)
        #expect(Method.get == "GET")
        #expect("GET" == Method.get)
        #expect(try Method("GET") == .get)
    }

    @Test func invalidMethod() {
        #expect(throws: HTTPError.invalidMethod) { try Method("") }
        #expect(throws: HTTPError.invalidMethod) { try Method(bytes: [UInt8]()) }
        #expect(throws: HTTPError.invalidMethod) { try Method(bytes: [0xC0]) }
        #expect(throws: HTTPError.invalidMethod) { try Method(bytes: [0x10]) }
    }

    @Test func isIdempotent() {
        #expect(Method.options.isIdempotent)
        #expect(Method.get.isIdempotent)
        #expect(Method.put.isIdempotent)
        #expect(Method.delete.isIdempotent)
        #expect(Method.head.isIdempotent)
        #expect(Method.trace.isIdempotent)
        #expect(Method.query.isIdempotent)
        #expect(!Method.post.isIdempotent)
        #expect(!Method.connect.isIdempotent)
        #expect(!Method.patch.isIdempotent)
    }

    @Test func extensionMethod() throws {
        #expect(try Method("WOW") == "WOW")
        #expect(try Method("wOw!!") == "wOw!!")
        let long = "This_is_a_very_long_method.It_is_valid_but_unlikely."
        #expect(try Method(long) == long)
        // The crate's inline/allocated split (15 and 16 bytes) is a storage
        // detail; both lengths must round-trip.
        let fifteen = String(repeating: "A", count: 15)
        let sixteen = String(repeating: "A", count: 16)
        #expect(try Method(fifteen).rawValue == fifteen)
        #expect(try Method(sixteen).rawValue == sixteen)
    }

    @Test func extensionMethodChars() throws {
        let valid = "!#$%&'*+-.^_`|~0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
        for c in valid {
            #expect(try Method(String(c)) == String(c), "\(c) is a valid method character")
        }
    }

    @Test func defaultAndDescription() {
        #expect(Method.patch.description == "PATCH")
        #expect(Method.get < Method.post)
    }
}
