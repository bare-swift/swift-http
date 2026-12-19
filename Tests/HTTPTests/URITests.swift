// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

// Ports http 1.6.0 src/uri/tests.rs, plus the tests in src/uri/authority.rs,
// path.rs, scheme.rs, port.rs and builder.rs.

import Testing
@testable import HTTP

/// The checks the crate's `test_parse!` macro runs after the per-case asserts.
private func checkRoundTrip(_ uri: URI, _ original: String, alternates: [String]) throws {
    #expect(uri == original, "partial eq to original str")
    let reparsed = try URI(uri.description)
    #expect(reparsed == original, "round trip still equals original str")
    for alternate in alternates {
        #expect(uri == alternate)
        #expect(uri == (try URI(alternate)))
    }
}

@Suite struct URIParseTests {
    @Test func testUriParsePathAndQuery() throws {
        let original = "/some/path/here?and=then&hello#and-bye"
        let uri = try URI(original)
        #expect(uri.scheme == nil)
        #expect(uri.authority == nil)
        #expect(uri.path == "/some/path/here")
        #expect(uri.query == "and=then&hello")
        #expect(uri.host == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUriParseAbsoluteForm() throws {
        let original = "http://127.0.0.1:61761/chunks"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("127.0.0.1:61761")))
        #expect(uri.path == "/chunks")
        #expect(uri.query == nil)
        #expect(uri.host == "127.0.0.1")
        #expect(uri.port == 61761)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUriParseAbsoluteFormWithoutPath() throws {
        let original = "https://127.0.0.1:61761"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("https")))
        #expect(uri.authority == (try URI.Authority("127.0.0.1:61761")))
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.host == "127.0.0.1")
        #expect(uri.port == 61761)
        try checkRoundTrip(uri, original, alternates: ["https://127.0.0.1:61761/"])
    }

    @Test func testUriParseAsteriskForm() throws {
        let original = "*"
        let uri = try URI(original)
        #expect(uri.scheme == nil)
        #expect(uri.authority == nil)
        #expect(uri.path == "*")
        #expect(uri.query == nil)
        #expect(uri.host == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUriParseAuthorityNoPort() throws {
        let original = "localhost"
        let uri = try URI(original)
        #expect(uri.scheme == nil)
        #expect(uri.authority == (try URI.Authority("localhost")))
        #expect(uri.path == "")
        #expect(uri.query == nil)
        #expect(uri.port == nil)
        #expect(uri.host == "localhost")
        try checkRoundTrip(uri, original, alternates: ["LOCALHOST", "LocaLHOSt"])
    }

    @Test func testUriAuthorityOnlyOneCharacterIssue197() throws {
        let original = "S"
        let uri = try URI(original)
        #expect(uri.scheme == nil)
        #expect(uri.authority == (try URI.Authority("S")))
        #expect(uri.path == "")
        #expect(uri.query == nil)
        #expect(uri.port == nil)
        #expect(uri.host == "S")
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUriParseAuthorityForm() throws {
        let original = "localhost:3000"
        let uri = try URI(original)
        #expect(uri.scheme == nil)
        #expect(uri.authority == (try URI.Authority("localhost:3000")))
        #expect(uri.path == "")
        #expect(uri.query == nil)
        #expect(uri.host == "localhost")
        #expect(uri.port == 3000)
        try checkRoundTrip(uri, original, alternates: ["localhosT:3000"])
    }

    @Test func testUriParseAbsoluteWithDefaultPortHttp() throws {
        let original = "http://127.0.0.1:80"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("127.0.0.1:80")))
        #expect(uri.host == "127.0.0.1")
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.port == 80)
        try checkRoundTrip(uri, original, alternates: ["http://127.0.0.1:80/"])
    }

    @Test func testUriParseAbsoluteWithDefaultPortHttps() throws {
        let original = "https://127.0.0.1:443"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("https")))
        #expect(uri.authority == (try URI.Authority("127.0.0.1:443")))
        #expect(uri.host == "127.0.0.1")
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.port == 443)
        try checkRoundTrip(uri, original, alternates: ["https://127.0.0.1:443/"])
    }

    @Test func testUriParseFragmentQuestionmark() throws {
        let original = "http://127.0.0.1/#?"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("127.0.0.1")))
        #expect(uri.host == "127.0.0.1")
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.port == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUriParsePathWithTerminatingQuestionmark() throws {
        let original = "http://127.0.0.1/path?"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("127.0.0.1")))
        #expect(uri.path == "/path")
        #expect(uri.query == "")
        #expect(uri.port == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUriParseAbsoluteFormWithEmptyPathAndNonemptyQuery() throws {
        let original = "http://127.0.0.1?foo=bar"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("127.0.0.1")))
        #expect(uri.path == "/")
        #expect(uri.query == "foo=bar")
        #expect(uri.port == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUriParseAbsoluteFormWithEmptyPathAndFragmentWithSlash() throws {
        let original = "http://127.0.0.1#foo/bar"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("127.0.0.1")))
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.port == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUriParseAbsoluteFormWithEmptyPathAndFragmentWithQuestionmark() throws {
        let original = "http://127.0.0.1#foo?bar"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("127.0.0.1")))
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.port == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUriParseLongHostWithNoScheme() throws {
        let original = "thequickbrownfoxjumpedoverthelazydogtofindthelargedangerousdragon.localhost"
        let uri = try URI(original)
        #expect(uri.scheme == nil)
        #expect(uri.authority == (try URI.Authority("thequickbrownfoxjumpedoverthelazydogtofindthelargedangerousdragon.localhost")))
        #expect(uri.path == "")
        #expect(uri.query == nil)
        #expect(uri.port == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUriParseLongHostWithPortAndNoScheme() throws {
        let original = "thequickbrownfoxjumpedoverthelazydogtofindthelargedangerousdragon.localhost:1234"
        let uri = try URI(original)
        #expect(uri.scheme == nil)
        #expect(uri.authority == (try URI.Authority("thequickbrownfoxjumpedoverthelazydogtofindthelargedangerousdragon.localhost:1234")))
        #expect(uri.path == "")
        #expect(uri.query == nil)
        #expect(uri.port == 1234)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUserinfo1() throws {
        let original = "http://a:b@127.0.0.1:1234/"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("a:b@127.0.0.1:1234")))
        #expect(uri.host == "127.0.0.1")
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.port == 1234)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUserinfo2() throws {
        let original = "http://a:b@127.0.0.1/"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("a:b@127.0.0.1")))
        #expect(uri.host == "127.0.0.1")
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.port == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUserinfo3() throws {
        let original = "http://a@127.0.0.1/"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("a@127.0.0.1")))
        #expect(uri.host == "127.0.0.1")
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.port == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUserinfoWithPort() throws {
        let original = "user@localhost:3000"
        let uri = try URI(original)
        #expect(uri.scheme == nil)
        #expect(uri.authority == (try URI.Authority("user@localhost:3000")))
        #expect(uri.path == "")
        #expect(uri.query == nil)
        #expect(uri.host == "localhost")
        #expect(uri.port == 3000)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testUserinfoPassWithPort() throws {
        let original = "user:pass@localhost:3000"
        let uri = try URI(original)
        #expect(uri.scheme == nil)
        #expect(uri.authority == (try URI.Authority("user:pass@localhost:3000")))
        #expect(uri.path == "")
        #expect(uri.query == nil)
        #expect(uri.host == "localhost")
        #expect(uri.port == 3000)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testIpv6() throws {
        let original = "http://[2001:0db8:85a3:0000:0000:8a2e:0370:7334]/"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("[2001:0db8:85a3:0000:0000:8a2e:0370:7334]")))
        #expect(uri.host == "[2001:0db8:85a3:0000:0000:8a2e:0370:7334]")
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.port == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testIpv6Shorthand() throws {
        let original = "http://[::1]/"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("[::1]")))
        #expect(uri.host == "[::1]")
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.port == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testIpv6Shorthand2() throws {
        let original = "http://[::]/"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("[::]")))
        #expect(uri.host == "[::]")
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.port == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testIpv6Shorthand3() throws {
        let original = "http://[2001:db8::2:1]/"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("[2001:db8::2:1]")))
        #expect(uri.host == "[2001:db8::2:1]")
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.port == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testIpv6WithPort() throws {
        let original = "http://[2001:0db8:85a3:0000:0000:8a2e:0370:7334]:8008/"
        let uri = try URI(original)
        #expect(uri.scheme == (try URI.Scheme("http")))
        #expect(uri.authority == (try URI.Authority("[2001:0db8:85a3:0000:0000:8a2e:0370:7334]:8008")))
        #expect(uri.host == "[2001:0db8:85a3:0000:0000:8a2e:0370:7334]")
        #expect(uri.path == "/")
        #expect(uri.query == nil)
        #expect(uri.port == 8008)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testPercentageEncodedPath() throws {
        let original = "/echo/abcdefgh_i-j%20/abcdefg_i-j%20478"
        let uri = try URI(original)
        #expect(uri.scheme == nil)
        #expect(uri.authority == nil)
        #expect(uri.host == nil)
        #expect(uri.path == "/echo/abcdefgh_i-j%20/abcdefg_i-j%20478")
        #expect(uri.query == nil)
        #expect(uri.port == nil)
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testPathPermissive() throws {
        let original = "/foo=bar|baz\\^~%"
        let uri = try URI(original)
        #expect(uri.path == "/foo=bar|baz\\^~%")
        try checkRoundTrip(uri, original, alternates: [])
    }

    @Test func testQueryPermissive() throws {
        let original = "/?foo={bar|baz}\\^`"
        let uri = try URI(original)
        #expect(uri.query == "foo={bar|baz}\\^`")
        try checkRoundTrip(uri, original, alternates: [])
    }
}

@Suite struct URITests {
    @Test func charTable() {
        // URI_CHARS maps each allowed byte to itself; spot-check the table.
        for byte in UInt8(0)...255 {
            let allowed = URIChars.isURIChar(byte)
            let expected = Array("!#$&'()*+,-./0123456789:;=?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[]_abcdefghijklmnopqrstuvwxyz~".utf8).contains(byte)
            #expect(allowed == expected, "byte \(byte)")
        }
    }

    @Test func uriParseError() {
        for input in [
            "http://", "htt:p//host", "hyper.rs/", "hyper.rs?key=val", "?key=val", "localhost/",
            "localhost?key=val", "\0", "http://[::1", "http://::1]", "localhost:8080:3030", "@",
            "http://username:password@/wut", "/?foo\rbar", "/?foo\nbar", "/?<", "/?>",
        ] {
            #expect(throws: HTTPError.self, "\(input.debugDescription)") { try URI(input) }
        }
    }

    @Test func maxURILength() {
        let uri = "http://localhost/" + String(repeating: "a", count: 70 * 1024)
        #expect(throws: HTTPError.invalidURI(.tooLong)) { try URI(uri) }
    }

    @Test func overflowingScheme() {
        let uri = String(repeating: "a", count: 256) + "://localhost/"
        #expect(throws: HTTPError.invalidURI(.schemeTooLong)) { try URI(uri) }
    }

    @Test func maxLengthScheme() throws {
        let uri = try URI(String(repeating: "a", count: 64) + "://localhost/")
        #expect(uri.scheme?.rawValue.count == 64)
    }

    @Test func uriToPathAndQuery() throws {
        for (input, expected) in [
            ("/", "/"), ("/foo?bar", "/foo?bar"), ("/foo?bar#nope", "/foo?bar"),
            ("http://hyper.rs", "/"), ("http://hyper.rs/", "/"), ("http://hyper.rs/path", "/path"),
            ("http://hyper.rs?query", "/?query"), ("*", "*"),
        ] {
            #expect(try URI(input).pathAndQuery?.description == expected, "\(input)")
        }
    }

    @Test func authorityURIPartsRoundTrip() throws {
        let s = "hyper.rs"
        let uri = try URI(s)
        #expect(uri == s)
        #expect(uri.description == s)
        let uri2 = try URI(parts: uri.parts)
        #expect(uri2 == s)
        #expect(uri2.description == s)
    }

    @Test func partialEqPathWithTerminatingQuestionmark() throws {
        #expect(try URI("/path?") == "/path")
    }

    @Test func defaultIsSlash() {
        #expect(URI() == "/")
        #expect(URI(static: "/hello") == "/hello")
    }

    @Test func staticRejectsInvalid() async {
        await #expect(processExitsWith: .failure) { _ = URI(static: "") }
    }
}

@Suite struct AuthorityTests {
    @Test func parseEmptyStringIsError() {
        #expect(throws: HTTPError.invalidURI(.empty)) { try URI.Authority("") }
    }

    @Test func equalToSelfOfSameAuthority() throws {
        let a = try URI.Authority("example.com")
        let b = try URI.Authority("EXAMPLE.COM")
        #expect(a == b)
        #expect(b == a)
        #expect(a.hashValue == b.hashValue)
    }

    @Test func notEqualToSelfOfDifferentAuthority() throws {
        #expect(try URI.Authority("example.com") != URI.Authority("test.com"))
    }

    @Test func equatesWithAString() throws {
        let authority = try URI.Authority("example.com")
        #expect(authority == "EXAMPLE.com")
        #expect("EXAMPLE.com" == authority)
        #expect(URI.Authority(static: "example.com") == "example.com")
        #expect(authority != "test.com")
        #expect("test.com" != authority)
    }

    @Test func comparesToSelf() throws {
        let a = try URI.Authority("abc.com")
        let b = try URI.Authority("def.com")
        #expect(a < b)
        #expect(b > a)
    }

    @Test func comparesWithAString() throws {
        let authority = try URI.Authority("def.com")
        #expect(authority < "ghi.com")
        #expect("ghi.com" > authority)
        #expect(authority > "abc.com")
        #expect("abc.com" < authority)
    }

    @Test func allowsPercentInUserinfo() throws {
        let s = "a%2f:b%2f@example.com"
        #expect(try URI.Authority(s) == s)
    }

    @Test func rejectsPercentInHostname() {
        #expect(throws: HTTPError.invalidURI(.invalidAuthority)) { try URI.Authority("example%2f.com") }
        #expect(throws: HTTPError.invalidURI(.invalidAuthority)) { try URI.Authority("a%2f:b%2f@example%2f.com") }
    }

    @Test func allowsPercentInIPv6Address() throws {
        let s = "[fe80::1:2:3:4%25eth0]"
        #expect(try URI.Authority(s) == s)
    }

    @Test func rejectObviouslyInvalidIPv6Address() {
        #expect(throws: HTTPError.invalidURI(.invalidAuthority)) {
            try URI.Authority("[0:1:2:3:4:5:6:7:8:9:10:11:12:13:14]")
        }
    }

    @Test func rejectsPercentOutsideIPv6Address() {
        #expect(throws: HTTPError.invalidURI(.invalidAuthority)) { try URI.Authority("1234%20[fe80::1:2:3:4]") }
        #expect(throws: HTTPError.invalidURI(.invalidAuthority)) { try URI.Authority("[fe80::1:2:3:4]%20") }
    }

    @Test func rejectsInvalidUTF8() {
        #expect(throws: HTTPError.invalidURI(.invalidUriChar)) { try URI.Authority(bytes: [0xC0]) }
    }

    @Test func rejectsInvalidUseOfBrackets() {
        #expect(throws: HTTPError.invalidURI(.invalidAuthority)) { try URI.Authority("[]@[") }
        #expect(throws: HTTPError.invalidURI(.invalidAuthority)) { try URI.Authority("]o[") }
    }

    @Test func fromStaticRejectsNonAuthority() async {
        #expect(throws: HTTPError.self) { try URI.Authority("https://127.0.0.1") }
        #expect(throws: HTTPError.self) { try URI.Authority("example.com/path") }
        #expect(throws: HTTPError.self) { try URI.Authority("example.com?query=1") }
        #expect(throws: HTTPError.self) { try URI.Authority("example.com#frag") }
        await #expect(processExitsWith: .failure) { _ = URI.Authority(static: "https://127.0.0.1") }
        await #expect(processExitsWith: .failure) { _ = URI.Authority(static: "example.com/path") }
        await #expect(processExitsWith: .failure) { _ = URI.Authority(static: "example.com?query=1") }
        await #expect(processExitsWith: .failure) { _ = URI.Authority(static: "example.com#frag") }
    }

    @Test func hostAndPort() throws {
        let a = try URI.Authority("user:pass@[::1]:8080")
        #expect(a.host == "[::1]")
        #expect(a.port == 8080)
        #expect(a.portString == "8080")
        #expect(try URI.Authority("[::1]").port == nil)
    }
}

@Suite struct PathAndQueryTests {
    private func pq(_ s: String) throws -> URI.PathAndQuery { try URI.PathAndQuery(s) }

    @Test func equality() throws {
        #expect(try pq("/hello/world&foo=bar") == pq("/hello/world&foo=bar"))
        #expect(try pq("/hello/world&foo=bar") != pq("/world&foo=bar"))
        let p = try pq("/hello/world&foo=bar")
        #expect(p == "/hello/world&foo=bar")
        #expect("/hello/world&foo=bar" == p)
        #expect(p != "/hello&foo=bar")
        #expect("/hello&foo=bar" != p)
    }

    @Test func comparisons() throws {
        #expect(try pq("/a/world&foo=bar") < pq("/b/world&foo=bar"))
        let p = try pq("/b/world&foo=bar")
        #expect(p < "/c/world&foo=bar")
        #expect("/c/world&foo=bar" > p)
        #expect(p > "/a/world&foo=bar")
        #expect("/a/world&foo=bar" < p)
    }

    @Test func ignoresValidPercentEncodings() throws {
        #expect(try pq("/a%20b?r=1").path == "/a%20b")
        #expect(try pq("/a/b?qr=%31").query == "qr=%31")
    }

    @Test func ignoresInvalidPercentEncodings() throws {
        #expect(try pq("/a%%b?r=1").path == "/a%%b")
        #expect(try pq("/aaa%").path == "/aaa%")
        #expect(try pq("/aaa%?r=1").path == "/aaa%")
        #expect(try pq("/aa%2").path == "/aa%2")
        #expect(try pq("/aa%2?r=1").path == "/aa%2")
        #expect(try pq("/a/b?qr=%3").query == "qr=%3")
    }

    @Test func allowUTF8() throws {
        #expect(try pq("/🍕").path == "/🍕")
        #expect(try pq("/test?pizza=🍕").query == "pizza=🍕")
    }

    @Test func rejects() {
        #expect(throws: HTTPError.self) { try URI.PathAndQuery(bytes: [UInt8(ascii: "/"), 0xFF]) }
        #expect(throws: HTTPError.self) { try URI.PathAndQuery(bytes: Array("/a?".utf8) + [0xFF]) }
        #expect(throws: HTTPError.invalidURI(.empty)) { try URI.PathAndQuery("") }
        #expect(throws: HTTPError.invalidURI(.pathDoesNotStartWithSlash)) { try URI.PathAndQuery("sneaky") }
        #expect(throws: HTTPError.self) { try URI.PathAndQuery(bytes: [UInt8(ascii: "/"), 0x7F]) }
        #expect(throws: HTTPError.self) { try URI.PathAndQuery(bytes: Array("/a?".utf8) + [0x7F]) }
    }

    @Test func rejectsTooLongPathAndQuery() {
        let path = "/" + String(repeating: "a", count: URI.maxLength) + "?query"
        #expect(throws: HTTPError.invalidURI(.tooLong)) { try URI.PathAndQuery(path) }
    }

    @Test func acceptsMaxLengthPathAndQuery() throws {
        let p = try pq("/" + String(repeating: "a", count: URI.maxLength - 2) + "?")
        #expect(p.rawValue.utf8.count == URI.maxLength)
        #expect(p.query == "")
    }

    @Test func jsonIsFine() throws {
        #expect(try pq(#"/{"bread":"baguette"}"#).path == #"/{"bread":"baguette"}"#)
    }
}

@Suite struct SchemeTests {
    @Test func schemeEqToStr() throws {
        for s in ["http", "https", "ftp", "my+funky+scheme"] {
            #expect(try URI.Scheme(s) == s)
        }
    }

    @Test func standardSchemeIsCaseInsensitive() throws {
        for (s, expected) in [("HTTP", URI.Scheme.http), ("hTtP", .http), ("HTTPS", .https)] {
            let parsed = try URI.Scheme(s)
            #expect(parsed == expected)
            #expect(parsed.rawValue == expected.rawValue)
            #expect(Set([expected]).contains(parsed))
        }
    }

    @Test func invalidSchemeIsError() {
        #expect(throws: HTTPError.self) { try URI.Scheme("my_funky_scheme") }
        #expect(throws: HTTPError.self) { try URI.Scheme(String(decoding: [0xC0], as: UTF8.self)) }
    }
}

@Suite struct PortTests {
    @Test func port() throws {
        let uri = try URI("http://example.com:8080/")
        #expect(uri.port == 8080)
        #expect(uri.authority?.portString == "8080")
        #expect(try URI("http://example.com/").port == nil)
    }
}

@Suite struct BuilderTests {
    @Test func buildFromStr() throws {
        let uri = try URI(scheme: "http", authority: "hyper.rs", pathAndQuery: "/foo?a=1")
        #expect(uri.scheme?.rawValue == "http")
        #expect(uri.authority?.host == "hyper.rs")
        #expect(uri.path == "/foo")
        #expect(uri.query == "a=1")
    }

    @Test func buildFromString() throws {
        for i in 1..<10 {
            let uri = try URI(pathAndQuery: "/foo?a=\(i)")
            #expect(uri.path == "/foo")
            #expect(uri.query == "a=\(i)")
        }
    }

    @Test func buildFromEmptyPathAndQuery() throws {
        let uri = try URI(scheme: "http", authority: "localhost:8080", pathAndQuery: "")
        #expect(uri == "http://localhost:8080")
        #expect(uri.path == "/")
    }

    @Test func emptyPathAndQueryRemainsStrict() {
        #expect(throws: HTTPError.self) { try URI.PathAndQuery("") }
    }

    @Test func authorityFormPathAndQueryRemainsStrict() {
        #expect(throws: HTTPError.self) { try URI(pathAndQuery: "localhost:8080") }
    }

    @Test func buildFromURI() throws {
        let original = URI()
        #expect(try URI(parts: original.parts) == original)
    }

    @Test func buildStarForHTTP2() throws {
        let uri = try URI(scheme: "https", authority: "example.com", pathAndQuery: "*")
        #expect(uri.scheme == .https)
        #expect(uri.host == "example.com")
        #expect(uri.path == "*")
        #expect(uri.description == "https://example.com")
    }

    @Test func partsErrors() throws {
        let scheme = URI.Scheme.http
        let authority = try URI.Authority("a.com")
        #expect(throws: HTTPError.invalidURIParts(.authorityMissing)) { try URI(parts: .init(scheme: scheme)) }
        #expect(throws: HTTPError.invalidURIParts(.pathAndQueryMissing)) {
            try URI(parts: .init(scheme: scheme, authority: authority))
        }
        #expect(throws: HTTPError.invalidURIParts(.schemeMissing)) {
            try URI(parts: .init(authority: authority, pathAndQuery: try URI.PathAndQuery("/")))
        }
    }
}
