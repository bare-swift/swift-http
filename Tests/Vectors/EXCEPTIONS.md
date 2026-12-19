# Test-parity exceptions

Per [RFC-0002](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0002-test-parity-policy.md), this file records how the tests differ from upstream.

## Source: `http` 1.6.0 (hyperium/http)

Ported:
- `tests/status_code.rs`: all tests, in `StatusCodeTests.swift`.
- `tests/header_map.rs`: all tests except those listed below, in `HeaderMapTests.swift`.
- `tests/header_map_fuzz.rs`: in `HeaderMapFuzzTests.swift`.
- Unit tests in `src/method.rs`, `src/header/name.rs`, `src/header/value.rs`, `src/header/map.rs`, `src/uri/*.rs`, `src/request.rs` and `src/lib.rs`.

Not ported:
- **Panic, unwinding, drop-order and Miri tests.** `drain_drop_immediately`, `ensure_miri_sharedreadonly_not_violated`, `ensure_miri_itermut_not_violated`, `ensure_miri_valueitermut_not_violated`, `into_iter_drop_panic_after_yielding_extra_value_double_drops`, and `retain_drop_panic_leaves_map_consistent` test Rust memory safety under panics. Swift has no unwinding, and its values are not dropped by hand. `retain_predicate_panic_leaves_map_consistent` is ported as `retainThrowLeavesMapConsistent`, with a typed throw in place of a panic.
- **`Extensions`.** The type map needs `Any` downcasting, so it is out of scope (RFC-0048). Its test is not ported.
- **`test_bounds` and `iter_size_hint`.** These check Rust auto traits and iterator size hints. `requestAndResponseAreSendable` checks `Sendable`, and `iterCount` checks that iteration yields `count` pairs.
- **`test_headermap_adaptive_hashing`.** It searches for colliding hashes in the crate's Robin Hood table. This port stores names in a `Dictionary`, which uses Swift's per-process seeded hashing. `manyNamesStayFindable` keeps the observable part: 520 names in a 2,500-capacity map are all retrievable.
- **`error.rs` and `extensions.rs` tests.** `http::Error` wraps every error kind; here each initializer throws `HTTPError` directly.
- **Doc tests and `README.md` doctest.**

Other differences:
- **Representation tests.** `name.rs` tests that construct `StandardHeader`, `HdrName` or `MaybeLower` values are expressed through `HeaderName(_:)`, `HeaderName(static:)` and equality. The method tests for the 15-byte inline and 16-byte allocated extension forms check that both lengths round-trip.
- **`should_panic` tests** use Swift Testing exit tests: `#expect(processExitsWith: .failure)`.
- **Entry API.** `HeaderMap::entry` is replaced by `values(for:)`, `append`, `replaceValues(for:with:)` (for `insert_mult`) and `removeValues(for:)` (for `remove_entry_mult`). `drain` returns an array of `(name?, value)` pairs.
- **Builders.** `uri::Builder` maps to `URI(scheme:authority:pathAndQuery:)`, and `Request::builder`/`Response::builder` to memberwise initializers.
- **`Port<T>`.** The port tests map to `URI.Authority.port` (`UInt16?`) and `portString`.
- **Fuzz test.** The crate uses quickcheck and `StdRng`. The port runs 100 fixed seeds of a SplitMix64 generator against a `Dictionary` model, with the same step weights, name and value generators, and checks.
- **`test_char_table`** checks the URI character class against the crate's allowed set, since there is no table to index.

## Added tests

- `StatusCodeTests.outOfRangeNumbers` and `canonicalReasonAndDescription`.
- `HeaderValueTests.opaqueBytesDoNotDecodeAsString`.
- `HeaderMapTests.maxNamesIsEnforced`: the 24,577th name throws `maxSizeReached`, and existing names still accept values.
- `AuthorityTests.hostAndPort`, `URITests.defaultIsSlash`, `BuilderTests.partsErrors`, and the `MessageTests` accessor and `Version` checks.
