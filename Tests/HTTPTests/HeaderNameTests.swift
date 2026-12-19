// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

// Ports http 1.6.0 src/header/name.rs tests. Tests that inspect the
// crate's private representation (StandardHeader, HdrName, MaybeLower)
// are expressed through the public API; see Tests/Vectors/EXCEPTIONS.md.

import Testing
@testable import HTTP

@Suite struct HeaderNameTests {
    @Test func parseInvalidHeaders() {
        for count in 0..<128 {
            let bytes = [UInt8](repeating: 1, count: count)
            #expect(throws: HTTPError.invalidHeaderName) { try HeaderName(bytes: bytes) }
        }
    }

    @Test func parseInvalidLongHeaders() {
        // The crate's scratch buffer is 64 bytes; names past it take another path.
        for length in [65, 66, 256] {
            for index in [0, 63, 64, length - 1] {
                for invalid: UInt8 in [0, UInt8(ascii: " "), UInt8(ascii: "\n"), 127, 128, 255] {
                    var bytes = [UInt8](repeating: UInt8(ascii: "a"), count: length)
                    bytes[index] = invalid
                    #expect(throws: HTTPError.invalidHeaderName, "byte \(invalid) at \(index) in \(length)") {
                        try HeaderName(bytes: bytes)
                    }
                }
            }
        }
    }

    @Test func invalidNameLengths() throws {
        #expect(throws: HTTPError.invalidHeaderName) { try HeaderName(bytes: [UInt8]()) }
        let long = [UInt8](repeating: UInt8(ascii: "a"), count: HeaderName.maxLength)
        #expect(try HeaderName(bytes: long).rawValue.utf8.count == HeaderName.maxLength)
        #expect(throws: HTTPError.invalidHeaderName) { try HeaderName(bytes: long + [UInt8(ascii: "a")]) }
    }

    @Test func fromBytesLowercases() throws {
        #expect(try HeaderName("Hello-World").rawValue == "hello-world")
        #expect(try HeaderName("hello-world") == HeaderName("HELLO-WORLD"))
        #expect(try HeaderName("VARY") == .vary)
        #expect(try HeaderName("vaary") != .vary)
    }

    @Test func fromStaticStd() {
        #expect(HeaderName(static: "vary") == .vary)
        #expect(HeaderName(static: "vaary") != .vary)
    }

    @Test func fromStaticCustom() {
        #expect(HeaderName(static: "customheader").rawValue == "customheader")
        let long = "longer-than-63--thisheaderislongerthansixtythreecharactersandthushandleddifferent"
        #expect(HeaderName(static: "longer-than-63--thisheaderislongerthansixtythreecharactersandthushandleddifferent").rawValue == long)
        #expect(HeaderName(static: "a").rawValue == "a")
    }

    @Test func allTokens() {
        _ = HeaderName(static: "!#$%&'*+-.^_`|~0123456789abcdefghijklmnopqrstuvwxyz")
    }

    @Test func fromStaticRejectsInvalid() async {
        await #expect(processExitsWith: .failure) { _ = HeaderName(static: "Vary") }
        await #expect(processExitsWith: .failure) { _ = HeaderName(static: "vary{}") }
        await #expect(processExitsWith: .failure) { _ = HeaderName(static: "custom header") }
        await #expect(processExitsWith: .failure) { _ = HeaderName(static: "CustomHeader") }
        await #expect(processExitsWith: .failure) {
            _ = HeaderName(static: "Longer-Than-63--ThisHeaderIsLongerThanSixtyThreeCharactersAndThusHandledDifferent")
        }
        await #expect(processExitsWith: .failure) {
            _ = HeaderName(static: "longer-than-63--thisheader{}{}{}{}islongerthansixtythreecharactersandthushandleddifferent")
        }
        await #expect(processExitsWith: .failure) { _ = HeaderName(static: "") }
    }

    @Test func fromLowercase() {
        for bytes in [
            [UInt8](repeating: 0, count: 10), [UInt8](repeating: UInt8(ascii: "A"), count: 10),
            [UInt8](repeating: 1, count: 10), [UInt8](repeating: 0xFF, count: 10),
            [UInt8](repeating: UInt8(ascii: "A"), count: 100), [UInt8](repeating: 1, count: 100),
            [UInt8](repeating: 0xFF, count: 100),
        ] {
            #expect(throws: HTTPError.invalidHeaderName) { try HeaderName(lowercase: bytes) }
        }
    }

    @Test func fromLowercaseRejectsDoubleQuote() {
        #expect(throws: HTTPError.invalidHeaderName) { try HeaderName(lowercase: Array("x-evil\"name".utf8)) }
    }

    @Test func compareWithString() {
        #expect(HeaderName.contentType == "Content-Type")
        #expect("content-type" == HeaderName.contentType)
        #expect(HeaderName.contentType != "content-length")
    }
}
