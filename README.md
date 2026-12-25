# swift-http

Shared HTTP types for Swift: methods, status codes, versions, header names and values, a header multimap, request-target URIs, and request and response heads. It's translated from the Rust [`http`](https://crates.io/crates/http) crate (1.6). It's Sendable and Foundation-free.

Part of the [bare-swift](https://github.com/bare-swift) ecosystem. The design is [RFC-0048](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0048-http1-connection-layer.md). These types are the vocabulary for `swift-http1`, the sans-IO HTTP/1.1 state machine, and for any other HTTP package.

## Install

```swift
.package(url: "https://github.com/bare-swift/swift-http.git", from: "0.1.1")
```

```swift
.product(name: "HTTP", package: "swift-http")
```

## Usage

```swift
import HTTP

var headers = HeaderMap<HeaderValue>()
headers.insert(HeaderValue(static: "text/plain"), for: .contentType)
headers.append(HeaderValue(static: "a=1"), for: .setCookie)
headers.append(HeaderValue(static: "b=2"), for: .setCookie)

headers[.contentType]               // "text/plain"
headers.values(for: .setCookie)     // ["a=1", "b=2"]
headers["Content-Type"]             // names are case-insensitive

let uri = try URI("https://example.com:8443/search?q=swift")
uri.scheme                          // https
uri.host                            // "example.com"
uri.port                            // 8443
uri.path                            // "/search"
uri.query                           // "q=swift"

let request = Request(
    head: RequestHead(method: .post, uri: uri, headers: headers),
    body: Array("hello".utf8)
)
let status = try StatusCode(404)
status.canonicalReason              // "Not Found"
```

- **Header names** are stored lower case. `HeaderName("Content-Type") == .contentType`.
- **Header values** built from a `String` must be visible ASCII, space or tab. Values built from bytes may also hold opaque bytes of 0x80 and above, which `string()` refuses to decode.
- **`HeaderMap`** holds at most 32,768 names. `insert` and `append` trap past that; `tryInsert`, `tryAppend` and `init(minimumCapacity:)` throw `HTTPError.maxSizeReached`.
- **`URI`** is a request target, not a general RFC 3986 URI. For that, use [swift-uri](https://github.com/bare-swift/swift-uri).

## Scope

The crate's `Extensions` type map is not ported: it needs `Any` downcasting. `Request` and `Response` builders are replaced by memberwise initializers, and the `HeaderMap` entry API by `values(for:)`, `append`, `replaceValues(for:with:)` and `removeValues(for:)`. See [Tests/Vectors/EXCEPTIONS.md](Tests/Vectors/EXCEPTIONS.md).

## License

Apache 2.0 with LLVM exception. See [NOTICE](NOTICE) for the upstream crate's license.
