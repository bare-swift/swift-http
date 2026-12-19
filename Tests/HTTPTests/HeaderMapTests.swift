// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

// Ports http 1.6.0 tests/header_map.rs and the src/header/map.rs unit
// tests. The Entry API is replaced by `values(for:)`, `append`,
// `replaceValues(for:with:)` and `removeValues(for:)`; tests about Rust
// unwinding, drop order and Miri are listed in Tests/Vectors/EXCEPTIONS.md.

import Testing
import HTTP

private func v(_ s: String) -> HeaderValue { try! HeaderValue(s) }
private func n(_ s: String) -> HeaderName { try! HeaderName(s) }
private func strings(_ values: [HeaderValue]) -> [String] { values.map { try! $0.string() } }

private let std: [HeaderName] = [
    .accept, .acceptCharset, .acceptEncoding, .acceptLanguage, .acceptRanges,
    .accessControlAllowCredentials, .accessControlAllowHeaders, .accessControlAllowMethods,
    .accessControlAllowOrigin, .accessControlExposeHeaders, .accessControlMaxAge,
    .accessControlRequestHeaders, .accessControlRequestMethod, .age, .allow, .altSvc,
    .authorization, .cacheControl, .cacheStatus, .cdnCacheControl, .connection,
    .contentDisposition, .contentEncoding, .contentLanguage, .contentLength, .contentLocation,
    .contentRange, .contentSecurityPolicy, .contentSecurityPolicyReportOnly, .contentType,
    .cookie, .dnt, .date, .etag, .expect, .expires, .forwarded, .from, .host, .ifMatch,
    .ifModifiedSince, .ifNoneMatch, .ifRange, .ifUnmodifiedSince, .lastModified, .link,
    .location, .maxForwards, .origin, .pragma, .proxyAuthenticate, .proxyAuthorization,
    .publicKeyPins, .publicKeyPinsReportOnly, .range, .referer, .referrerPolicy, .retryAfter,
    .server, .setCookie, .strictTransportSecurity, .te, .trailer, .transferEncoding,
    .userAgent, .upgrade, .upgradeInsecureRequests, .vary, .via, .warning, .wwwAuthenticate,
    .xContentTypeOptions, .xDnsPrefetchControl, .xFrameOptions, .xXssProtection,
]

@Suite struct HeaderMapTests {
    @Test func smoke() {
        var headers = HeaderMap<HeaderValue>()
        #expect(headers["hello"] == nil)
        let name = n("hello")
        #expect(!headers.contains(name))
        headers.insert(v("world"), for: name)
        #expect(headers["hello"] != nil)
        #expect(headers[name] == "world")
        headers.append(v("zomg"), for: name)
        #expect(strings(headers.values(for: name)) == ["world", "zomg"])
    }

    @Test func reserveOverCapacity() throws {
        var headers = try HeaderMap<UInt32>(minimumCapacity: 32)
        #expect(throws: HTTPError.maxSizeReached) { try headers.reserve(50_000) }
    }

    @Test func withCapacityMax() throws {
        _ = try HeaderMap<UInt32>(minimumCapacity: 24_576)
    }

    @Test func withCapacityOverflow() {
        #expect(throws: HTTPError.maxSizeReached) { try HeaderMap<UInt32>(minimumCapacity: 24_577) }
    }

    @Test func extendSizeHintAboveCapacity() {
        let pairs = Array(repeating: (HeaderName(static: "h"), HeaderValue(static: "0")), count: 24_577)
        let map = HeaderMap(pairs)
        #expect(map.count == 24_577)
        #expect(map.namesCount == 1)
    }

    @Test func reserveOverflow() {
        var headers = HeaderMap<UInt32>()
        #expect(throws: HTTPError.maxSizeReached) { try headers.reserve(Int.max) }
    }

    @Test func reserve() throws {
        var headers = HeaderMap<Int>()
        #expect(headers.capacity == 0)
        try headers.reserve(8)
        let reserved = headers.capacity
        #expect(reserved >= 8)
        for i in 0..<8 { headers.insert(i, for: n("h\(i)")) }
        #expect(headers.capacity == reserved, "unexpected reallocation")
    }

    @Test func drain() {
        var headers = HeaderMap<HeaderValue>()
        headers.insert(v("world"), for: n("hello"))
        var drained = headers.drain()
        #expect(drained.count == 1)
        #expect(drained[0].name?.rawValue == "hello")
        #expect(drained[0].value == "world")
        #expect(headers.isEmpty)

        headers.insert(v("world"), for: n("hello"))
        headers.insert(v("bar"), for: n("zomg"))
        headers.append(v("world2"), for: n("hello"))
        drained = headers.drain()
        #expect(drained.count == 3)
        #expect(drained[0].name?.rawValue == "hello")
        #expect(drained[0].value == "world")
        #expect(drained[1].name == nil)
        #expect(drained[1].value == "world2")
        #expect(drained[2].name?.rawValue == "zomg")
        #expect(drained[2].value == "bar")
    }

    @Test func drainForget() {
        var headers = HeaderMap<HeaderValue>()
        headers.insert(v("world"), for: n("hello"))
        headers.insert(v("bar"), for: n("zomg"))
        #expect(headers.count == 2)
        _ = headers.drain()
        #expect(headers.count == 0)
    }

    @Test func drainEntry() {
        var headers = HeaderMap<HeaderValue>()
        headers.insert(v("world"), for: n("hello"))
        headers.insert(v("foo"), for: n("zomg"))
        headers.append(v("world2"), for: n("hello"))
        headers.insert(v("words"), for: n("more"))
        headers.append(v("insertions"), for: n("more"))
        #expect(headers.count == 5)
        let old = headers.replaceValues(for: n("hello"), with: v("wat"))
        #expect(strings(old) == ["world", "world2"])
        #expect(headers.count == 5 - 2 + 1)
    }

    @Test func insertMultWithMoreThanTwoValues() {
        var headers = HeaderMap<HeaderValue>()
        for value in ["a", "b", "c", "d"] { headers.append(v(value), for: n("hello")) }
        headers.append(v("x"), for: n("other"))
        headers.append(v("y"), for: n("other"))
        #expect(strings(headers.replaceValues(for: n("hello"), with: v("new"))) == ["a", "b", "c", "d"])
        #expect(headers.count == 3)
        #expect(strings(headers.values(for: "hello")) == ["new"])
        #expect(strings(headers.values(for: "other")) == ["x", "y"])
        headers.append(v("again"), for: n("hello"))
        #expect(strings(headers.values(for: "hello")) == ["new", "again"])
    }

    @Test func eq() {
        var a = HeaderMap<HeaderValue>()
        var b = HeaderMap<HeaderValue>()
        #expect(a == b)
        a.insert(v("world"), for: n("hello"))
        #expect(a != b)
        b.insert(v("world"), for: n("hello"))
        #expect(a == b)
        a.insert(v("bar"), for: n("foo"))
        a.append(v("baz"), for: n("foo"))
        #expect(a != b)
        b.insert(v("bar"), for: n("foo"))
        #expect(a != b)
        b.append(v("baz"), for: n("foo"))
        #expect(a == b)
        a.append(v("a"), for: n("a"))
        a.append(v("b"), for: n("a"))
        b.append(v("b"), for: n("a"))
        b.append(v("a"), for: n("a"))
        #expect(a != b)
    }

    @Test func intoHeaderName() {
        var m = HeaderMap<HeaderValue>()
        m.insert(v("localhost"), for: .host)
        m.insert(v("*/*"), for: .accept)
        m.insert(v("keep-alive"), for: n("connection"))
        m.append(v("/"), for: .location)
        m.append(v("bob"), for: .via)
        m.append(v("chunked"), for: n("transfer-encoding"))
        #expect(m.count == 6)
    }

    @Test func asHeaderName() {
        var m = HeaderMap<HeaderValue>()
        let value = v("localhost")
        m.insert(value, for: .host)
        #expect(m["host"] == value)
        #expect(m[.host] == value)
        #expect(m[String("host")] == value)
    }

    @Test func insertAllStdHeaders() {
        var m = HeaderMap<HeaderValue>()
        for (i, header) in std.enumerated() {
            m.insert(v(header.rawValue), for: header)
            for j in 0...i { #expect(m[std[j]] == std[j].rawValue) }
            if i != 0 {
                for j in (i + 1)..<std.count { #expect(m[std[j]] == nil, "contained \(std[j]); j=\(j)") }
            }
        }
    }

    @Test func insert79CustomStdHeaders() {
        var h = HeaderMap<HeaderValue>()
        let headers = (0..<79).map { n("\(std[$0 % std.count].rawValue)-\($0)") }
        for (i, header) in headers.enumerated() {
            h.insert(v(header.rawValue), for: header)
            for j in 0...i { #expect(h[headers[j]] == headers[j].rawValue) }
            for j in (i + 1)..<headers.count { #expect(h[headers[j]] == nil) }
        }
    }

    @Test func appendMultipleValues() {
        var map = HeaderMap<HeaderValue>()
        map.append(v("json"), for: .contentType)
        map.append(v("html"), for: .contentType)
        map.append(v("xml"), for: .contentType)
        #expect(strings(map.values(for: .contentType)) == ["json", "html", "xml"])
    }

    @Test func getInvalid() {
        var headers = HeaderMap<HeaderValue>()
        headers.insert(v("bar"), for: n("foo"))
        #expect(headers["Evil\r\nKey"] == nil)
    }

    @Test func insertInvalid() {
        #expect(throws: HTTPError.invalidHeaderName) { try HeaderName("evil\r\nfoo") }
    }

    @Test func valueHtab() {
        _ = HeaderValue(static: "hello\tworld")
        #expect((try? HeaderValue("hello\tworld")) != nil)
    }

    private func sixHeaders() -> HeaderMap<HeaderValue> {
        var headers = HeaderMap<HeaderValue>()
        headers.insert(v("1.1 example.com"), for: .via)
        headers.insert(v("cookie_1=value 1"), for: .setCookie)
        headers.append(v("cookie_2=value 2"), for: .setCookie)
        headers.append(v("1.1 other.com"), for: .via)
        headers.append(v("cookie_3=value 3"), for: .setCookie)
        headers.insert(v("*"), for: .vary)
        return headers
    }

    @Test func removeMultipleA() {
        var headers = sixHeaders()
        #expect(headers.count == 6)
        #expect(headers.remove(.setCookie) == v("cookie_1=value 1"))
        #expect(headers.count == 3)
        #expect(headers.remove(.via) == v("1.1 example.com"))
        #expect(headers.count == 1)
        #expect(headers.remove(.vary) == v("*"))
        #expect(headers.count == 0)
    }

    @Test func removeMultipleB() {
        var headers = sixHeaders()
        #expect(headers.remove(.vary) == v("*"))
        #expect(headers.count == 5)
        #expect(headers.remove(.via) == v("1.1 example.com"))
        #expect(headers.count == 3)
        #expect(headers.remove(.setCookie) == v("cookie_1=value 1"))
        #expect(headers.count == 0)
    }

    @Test func removeEntryMulti0() {
        var headers = HeaderMap<HeaderValue>()
        #expect(headers.removeValues(for: .setCookie).isEmpty)
        #expect(headers.count == 0)
    }

    @Test func removeEntryMulti0Others() {
        var headers = HeaderMap<HeaderValue>()
        headers.insert(v("1.1 example.com"), for: .via)
        headers.append(v("1.1 other.com"), for: .via)
        #expect(headers.removeValues(for: .setCookie).isEmpty)
        #expect(headers.count == 2)
    }

    @Test func removeEntryMulti1() {
        var headers = HeaderMap<HeaderValue>()
        headers.insert(v("cookie_1=value 1"), for: .setCookie)
        #expect(headers.removeValues(for: .setCookie).count == 1)
        #expect(headers.count == 0)
    }

    @Test func removeEntryMulti1Other() {
        var headers = HeaderMap<HeaderValue>()
        headers.insert(v("cookie_1=value 1"), for: .setCookie)
        headers.insert(v("1.1 example.com"), for: .via)
        #expect(headers.removeValues(for: .setCookie).count == 1)
        #expect(headers.count == 1)
        #expect(headers.removeValues(for: .via).count == 1)
        #expect(headers.count == 0)
    }

    @Test func removeEntryMulti2() {
        var headers = HeaderMap<HeaderValue>()
        headers.insert(v("cookie_1=value 1"), for: .setCookie)
        headers.append(v("cookie_2=value 2"), for: .setCookie)
        #expect(headers.removeValues(for: .setCookie).count == 2)
        #expect(headers.count == 0)
    }

    @Test func removeEntryMulti3() {
        var headers = HeaderMap<HeaderValue>()
        headers.insert(v("cookie_1=value 1"), for: .setCookie)
        headers.append(v("cookie_2=value 2"), for: .setCookie)
        headers.append(v("cookie_3=value 3"), for: .setCookie)
        #expect(headers.removeValues(for: .setCookie).count == 3)
        #expect(headers.count == 0)
    }

    @Test func removeEntryMulti3Others() {
        var headers = sixHeaders()
        #expect(headers.removeValues(for: .setCookie).count == 3)
        #expect(headers.count == 3)
        #expect(headers.removeValues(for: .via).count == 2)
        #expect(headers.count == 1)
        #expect(headers.removeValues(for: .vary).count == 1)
        #expect(headers.count == 0)
    }

    @Test func removeEntry3OthersA() {
        var headers = sixHeaders()
        #expect(headers.removeValues(for: .setCookie).first == v("cookie_1=value 1"))
        #expect(headers.count == 3)
        #expect(headers.removeValues(for: .via).first == v("1.1 example.com"))
        #expect(headers.count == 1)
        #expect(headers.removeValues(for: .vary).first == v("*"))
        #expect(headers.count == 0)
    }

    @Test func removeEntry3OthersB() {
        var headers = sixHeaders()
        #expect(headers.removeValues(for: .vary).first == v("*"))
        #expect(headers.count == 5)
        #expect(headers.removeValues(for: .via).first == v("1.1 example.com"))
        #expect(headers.count == 3)
        #expect(headers.removeValues(for: .setCookie).first == v("cookie_1=value 1"))
        #expect(headers.count == 0)
    }

    @Test func iterCount() {
        for counts in [[], [1], [3], [1, 1], [3, 1, 2]] {
            var headers = HeaderMap<HeaderValue>()
            for (i, count) in counts.enumerated() {
                for _ in 0..<count { headers.append(HeaderValue(static: "x"), for: n("header-\(i)")) }
            }
            #expect(Array(headers).count == headers.count)
            #expect(headers.allValues.count == headers.count)
        }
    }

    @Test func retainByName() {
        var headers = HeaderMap<HeaderValue>()
        headers.insert(v("close"), for: .connection)
        headers.insert(v("1.1 example.com"), for: .via)
        headers.append(v("1.1 other.com"), for: .via)
        headers.insert(v("trailers"), for: .te)
        headers.insert(v("*"), for: .vary)
        headers.retain { name, _ in name != .connection && name != .via }
        #expect(headers.count == 2)
        #expect(headers.namesCount == 2)
        #expect(!headers.contains(.connection))
        #expect(!headers.contains(.via))
        #expect(headers[.te] == "trailers")
        #expect(headers[.vary] == "*")
    }

    @Test func retainDropsFirstValue() {
        var headers = HeaderMap<HeaderValue>()
        for value in ["a", "b", "c"] { headers.append(v(value), for: .setCookie) }
        headers.retain { _, value in value != "a" }
        #expect(headers.count == 2)
        #expect(headers[.setCookie] == "b")
        #expect(strings(headers.values(for: .setCookie)) == ["b", "c"])
    }

    @Test func retainDropsMiddleAndLastValues() {
        var headers = HeaderMap<HeaderValue>()
        for value in ["a", "b", "c", "d", "e"] { headers.append(v(value), for: .setCookie) }
        headers.retain { _, value in value != "b" && value != "e" }
        #expect(headers.count == 3)
        #expect(strings(headers.values(for: .setCookie)) == ["a", "c", "d"])
        headers.append(v("f"), for: .setCookie)
        #expect(strings(headers.values(for: .setCookie)) == ["a", "c", "d", "f"])
        #expect(headers.values(for: .setCookie).last == "f")
        #expect(headers.values(for: .setCookie).first == "a")
    }

    @Test func retainDropsAllValuesOfAName() {
        var headers = HeaderMap<HeaderValue>()
        headers.append(v("a"), for: .setCookie)
        headers.append(v("b"), for: .setCookie)
        headers.insert(v("*"), for: .vary)
        headers.append(v("x"), for: .via)
        headers.append(v("y"), for: .via)
        headers.retain { name, _ in name != .setCookie }
        #expect(headers.count == 3)
        #expect(headers.namesCount == 2)
        #expect(headers[.setCookie] == nil)
        #expect(headers.values(for: .setCookie).isEmpty)
        #expect(headers[.vary] == "*")
        #expect(strings(headers.values(for: .via)) == ["x", "y"])
    }

    @Test func retainVisitsEveryValueOnceAndAllowsMutation() {
        var headers = HeaderMap<UInt32>()
        headers.insert(1, for: n("x-a"))
        headers.append(2, for: n("x-b"))
        headers.append(3, for: n("x-b"))
        headers.append(4, for: n("x-b"))
        headers.insert(5, for: n("x-c"))
        var seen: [String] = []
        headers.retain { name, value in
            seen.append("\(name.rawValue)=\(value)")
            value *= 10
            return value != 30
        }
        #expect(seen.sorted() == ["x-a=1", "x-b=2", "x-b=3", "x-b=4", "x-c=5"])
        #expect(headers.count == 4)
        #expect(headers["x-a"] == 10)
        #expect(headers.values(for: "x-b") == [20, 40])
        #expect(headers["x-c"] == 50)
    }

    @Test func retainAllAndNone() {
        var headers = HeaderMap<HeaderValue>()
        headers.retain { _, _ in false }
        #expect(headers.isEmpty)
        headers.insert(v("*"), for: .vary)
        headers.append(v("x"), for: .via)
        headers.append(v("y"), for: .via)
        headers.retain { _, _ in true }
        #expect(headers.count == 3)
        #expect(strings(headers.values(for: .via)) == ["x", "y"])
        headers.retain { _, _ in false }
        #expect(headers.isEmpty)
        #expect(headers.namesCount == 0)
        #expect(headers[.vary] == nil)
        #expect(headers[.via] == nil)
        headers.insert(v("*"), for: .vary)
        headers.append(v("z"), for: .via)
        #expect(headers.count == 2)
        #expect(headers[.vary] == "*")
        #expect(strings(headers.values(for: .via)) == ["z"])
    }

    @Test func retainManyEntries() {
        var headers = HeaderMap<Int>()
        for i in 0..<500 {
            let name = n("x-header-\(i)")
            headers.insert(i, for: name)
            if i % 3 == 0 {
                headers.append(i + 1000, for: name)
                headers.append(i + 2000, for: name)
            }
        }
        headers.retain { _, value in value % 2 == 0 }
        var expectedCount = 0
        for i in 0..<500 {
            let expected = (i % 3 == 0 ? [i, i + 1000, i + 2000] : [i]).filter { $0 % 2 == 0 }
            #expect(headers.values(for: "x-header-\(i)") == expected)
            expectedCount += expected.count
        }
        #expect(headers.count == expectedCount)
        #expect(Array(headers).count == expectedCount)
    }

    struct Stop: Error {}

    @Test func retainThrowLeavesMapConsistent() {
        var headers = HeaderMap<HeaderValue>()
        for value in ["a", "b", "c", "d"] { headers.append(v(value), for: .setCookie) }
        headers.insert(v("*"), for: .vary)
        headers.insert(v("x"), for: .via)
        var calls = 0
        #expect(throws: Stop.self) {
            try headers.retain { (_, value) throws(Stop) -> Bool in
                calls += 1
                if calls >= 4 { throw Stop() }
                return value != "a" && value != "b"
            }
        }
        let count = headers.count
        #expect(Array(headers).count == count)
        #expect(headers.names.map { headers.values(for: $0).count }.reduce(0, +) == count)
        headers.retain { _, _ in true }
        #expect(headers.count == count)
        headers.retain { _, _ in false }
        #expect(headers.isEmpty)
    }

    @Test func skipDuplicatesDuringKeyIteration() throws {
        var map = HeaderMap<HeaderValue>()
        try map.tryAppend(HeaderValue(static: "a"), for: n("a"))
        try map.tryAppend(HeaderValue(static: "b"), for: n("a"))
        #expect(map.names.count == map.namesCount)
    }

    @Test func manyNamesStayFindable() throws {
        // Stands in for the crate's adaptive-hashing test: many names in a
        // large table must all remain retrievable.
        var map = try HeaderMap<Int>(minimumCapacity: 2500)
        for i in 0..<520 { map.insert(i, for: n("x-header-\(i)")) }
        for i in 0..<520 { #expect(map["x-header-\(i)"] == i) }
    }

    @Test func maxNamesIsEnforced() throws {
        var map = HeaderMap<Int>()
        for i in 0..<24_576 { try map.tryInsert(i, for: n("h\(i)")) }
        #expect(throws: HTTPError.maxSizeReached) { try map.tryInsert(0, for: n("one-more")) }
        // Existing names still accept values.
        #expect(try map.tryAppend(1, for: n("h0")))
    }
}
