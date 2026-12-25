# Changelog

All notable changes to this package are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the package uses [Semantic Versioning](https://semver.org/).

## [0.2.0] - 2026-12-25

### Changed

- Faster on the request path, with no API change. `HeaderMap` lookups, iteration and appends are `@inlinable`, so they specialize in the caller instead of going through generic metadata on every call. `URI.Authority.host`, `port` and `portString` scan bytes instead of splitting strings. `HeaderValue(bytes:)` copies through `ContiguousArray`. Together with swift-http1 0.1.1 this halves the cost of one client request (13.5 µs to 5.7 µs in swift-http-client's micro-benchmark).

## [0.1.0] - 2026-12-19

### Added

- `Method`, `StatusCode` and `Version`, with the standard constants and reason phrases.
- `HeaderName`, lower-cased and validated, with constants for the 81 standard headers.
- `HeaderValue`, byte-backed, with a sensitive flag that hides the value from `debugDescription`.
- `HeaderMap`, a multimap that keeps the order of values per name. It has `insert`, `append`, `remove`, `removeValues(for:)`, `replaceValues(for:with:)`, `retain`, `drain`, and throwing `try` forms that enforce the crate's size limit.
- `URI`, a strict request-target parser covering origin, absolute, authority and asterisk forms, plus `URI.Scheme`, `URI.Authority`, `URI.PathAndQuery` and `URI.Parts`.
- `RequestHead`, `ResponseHead`, `Request<Body>` and `Response<Body>`.
- `HTTPError`, a non-frozen error enum, with `URIErrorKind`.
