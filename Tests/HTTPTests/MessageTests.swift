// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

// Ports http 1.6.0 src/request.rs, src/response.rs and src/lib.rs tests.

import Testing
import HTTP

@Suite struct MessageTests {
    @Test func canMapABodyFromOneTypeToAnother() {
        let request = Request(body: "some string")
        let mapped = request.map { body -> UInt32 in
            #expect(body == "some string")
            return 123
        }
        #expect(mapped.body == 123)
    }

    @Test func responseMap() {
        let response = Response(head: ResponseHead(status: .notFound), body: [UInt8]())
        let mapped = response.map { $0.count }
        #expect(mapped.status == .notFound)
        #expect(mapped.body == 0)
    }

    @Test func requestAndResponseAreSendable() {
        func assertSendable<T: Sendable>(_: T.Type) {}
        assertSendable(Request<Void>.self)
        assertSendable(Response<Void>.self)
    }

    @Test func headersAreMutableThroughTheMessage() {
        var request = Request(body: ())
        request.headers.insert(HeaderValue(static: "example.com"), for: .host)
        #expect(request.head.headers[.host] == "example.com")
        #expect(request.method == .get)
        #expect(request.uri == "/")
        #expect(request.version == .http11)
    }

    @Test func versionDescription() {
        #expect(Version.http09.description == "HTTP/0.9")
        #expect(Version.http10.description == "HTTP/1.0")
        #expect(Version.http11.description == "HTTP/1.1")
        #expect(Version.http2.description == "HTTP/2.0")
        #expect(Version.http3.description == "HTTP/3.0")
        #expect(Version.http10 < Version.http11)
    }
}
