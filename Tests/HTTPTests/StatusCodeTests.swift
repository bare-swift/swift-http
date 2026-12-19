// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

// Ports http 1.6.0 tests/status_code.rs.

import Testing
import HTTP

@Suite struct StatusCodeTests {
    @Test func fromBytes() {
        for ok in ["100", "101", "199", "200", "250", "299", "321", "399", "499", "599", "600", "999"] {
            #expect((try? StatusCode(ok)) != nil, "\(ok)")
        }
        for notOK in ["0", "00", "10", "40", "99", "000", "010", "099", "1000", "1999"] {
            #expect(throws: HTTPError.invalidStatusCode) { try StatusCode(notOK) }
        }
    }

    @Test func equatesWithUInt16() throws {
        let status = try StatusCode(200)
        #expect(200 == status)
        #expect(status == 200)
    }

    @Test func roundtrip() throws {
        for code in UInt16(100)..<1000 {
            let status = try StatusCode(String(code))
            #expect(status.code == code)
            #expect(status.string == String(code))
        }
    }

    @Test func outOfRangeNumbers() {
        #expect(throws: HTTPError.invalidStatusCode) { try StatusCode(UInt16(99)) }
        #expect(throws: HTTPError.invalidStatusCode) { try StatusCode(UInt16(1000)) }
    }

    @Test func isInformational() throws {
        #expect(try StatusCode(100).isInformational)
        #expect(try StatusCode(199).isInformational)
        #expect(try !StatusCode(200).isInformational)
    }

    @Test func isSuccess() throws {
        #expect(try StatusCode(200).isSuccess)
        #expect(try StatusCode(299).isSuccess)
        #expect(try !StatusCode(199).isSuccess)
        #expect(try !StatusCode(300).isSuccess)
    }

    @Test func isRedirection() throws {
        #expect(try StatusCode(300).isRedirection)
        #expect(try StatusCode(399).isRedirection)
        #expect(try !StatusCode(299).isRedirection)
        #expect(try !StatusCode(400).isRedirection)
    }

    @Test func isClientError() throws {
        #expect(try StatusCode(400).isClientError)
        #expect(try StatusCode(499).isClientError)
        #expect(try !StatusCode(399).isClientError)
        #expect(try !StatusCode(500).isClientError)
    }

    @Test func isServerError() throws {
        #expect(try StatusCode(500).isServerError)
        #expect(try StatusCode(599).isServerError)
        #expect(try !StatusCode(499).isServerError)
        #expect(try !StatusCode(600).isServerError)
    }

    @Test func canonicalReasonAndDescription() throws {
        #expect(StatusCode.notFound.canonicalReason == "Not Found")
        #expect(StatusCode.ok.description == "200 OK")
        #expect(try StatusCode(599).description == "599 <unknown status code>")
        #expect(StatusCode.imATeapot.code == 418)
        #expect(StatusCode.continue.code == 100)
    }
}
