// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

// Ports http 1.6.0 tests/header_map_fuzz.rs: random insert, append, remove
// and retain steps run against HeaderMap and a plain dictionary model, which
// must agree after every step. The crate uses quickcheck and StdRng; this
// port uses fixed SplitMix64 seeds so failures reproduce.

import Testing
import HTTP

struct SplitMix64 {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func below(_ bound: Int) -> Int { Int(next() % UInt64(bound)) }
    mutating func range(_ r: Range<Int>) -> Int { r.lowerBound + below(r.count) }
    mutating func ratio(_ numerator: Int, _ denominator: Int) -> Bool { below(denominator) < numerator }
}

private let standard: [HeaderName] = [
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
    .publicKeyPins, .publicKeyPinsReportOnly, .range, .referer, .referrerPolicy, .refresh,
    .retryAfter, .secWebsocketAccept, .secWebsocketExtensions, .secWebsocketKey,
    .secWebsocketProtocol, .secWebsocketVersion, .server, .setCookie, .strictTransportSecurity,
    .te, .trailer, .transferEncoding, .upgrade, .upgradeInsecureRequests, .userAgent, .vary,
    .via, .warning, .wwwAuthenticate, .xContentTypeOptions, .xDnsPrefetchControl,
    .xFrameOptions, .xXssProtection,
]

private let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVabcdefghilpqrstuvwxyz----".utf8)

private func genString(_ rng: inout SplitMix64, _ min: Int, _ max: Int) -> [UInt8] {
    (0..<rng.range(min..<max)).map { _ in alphabet[rng.below(alphabet.count)] }
}

private func genName(_ rng: inout SplitMix64) -> HeaderName {
    if rng.ratio(1, 2) { return standard[rng.below(standard.count)] }
    return try! HeaderName(bytes: genString(&rng, 1, 25))
}

private func genValue(_ rng: inout SplitMix64) -> HeaderValue {
    try! HeaderValue(bytes: genString(&rng, 0, 70))
}

private func keep(_ value: HeaderValue, _ modulus: Int, _ residue: Int) -> Bool {
    value.bytes.reduce(0) { $0 + Int($1) } % modulus != residue
}

@Suite struct HeaderMapFuzzTests {
    @Test(arguments: 0..<100)
    func headerMapFuzz(seed: Int) {
        var rng = SplitMix64(state: UInt64(seed) &* 0x1234_5678_9ABC_DEF1)
        var map = HeaderMap<HeaderValue>()
        var model: [HeaderName: [HeaderValue]] = [:]
        let steps = rng.range(5..<500)
        let weights = (insert: rng.range(1..<10), remove: rng.range(1..<10),
                       append: rng.range(1..<10), retain: rng.range(0..<3))
        let sum = weights.insert + weights.remove + weights.append + weights.retain

        func name(_ weight: Int) -> HeaderName {
            var existing = rng.ratio(1, abs(weight))
            if weight < 0 { existing.toggle() }
            if existing, !model.isEmpty {
                let keys = model.keys.sorted()
                return keys[rng.below(keys.count)]
            }
            return genName(&rng)
        }

        for _ in 0..<steps {
            var pick = rng.below(sum)
            if pick < weights.insert {
                let n = name(4)
                let value = genValue(&rng)
                let old = model.updateValue([value], forKey: n)?.first
                #expect(map.insert(value, for: n) == old)
            } else if (pick - weights.insert) < weights.remove {
                let n = name(-4)
                let old = model.removeValue(forKey: n)?.first
                #expect(map.remove(n) == old)
            } else {
                pick -= weights.insert + weights.remove
                if pick < weights.append {
                    let n = name(-5)
                    let value = genValue(&rng)
                    let existed = !(model[n]?.isEmpty ?? true)
                    model[n, default: []].append(value)
                    #expect(map.append(value, for: n) == existed)
                } else {
                    let modulus = rng.range(1..<5)
                    let residue = rng.range(0..<modulus)
                    for (key, values) in model {
                        let kept = values.filter { keep($0, modulus, residue) }
                        model[key] = kept.isEmpty ? nil : kept
                    }
                    let before = map.count
                    var calls = 0
                    map.retain { _, value in
                        calls += 1
                        return keep(value, modulus, residue)
                    }
                    #expect(calls == before)
                }
            }

            #expect(model.count == map.namesCount)
            #expect(model.values.map(\.count).reduce(0, +) == map.count)
            #expect(Array(map).count == map.count)
            for (key, values) in model {
                #expect(map[key] == values.first)
                #expect(map.values(for: key) == values)
            }
        }
    }
}
