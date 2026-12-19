# ``HTTP``

Shared HTTP types, translated from the Rust `http` crate.

## Overview

`HTTP` is the vocabulary layer of the bare-swift HTTP stack described in RFC-0048. It performs
no I/O. Protocol packages such as `swift-http1` read and write these types.

```swift
import HTTP

var headers = HeaderMap<HeaderValue>()
headers.insert(HeaderValue(static: "text/plain"), for: .contentType)
let request = Request(
    head: RequestHead(method: .get, uri: try URI("/index.html"), headers: headers),
    body: ()
)
```

## Topics

### Requests and responses

- ``Request``
- ``Response``
- ``RequestHead``
- ``ResponseHead``
- ``Method``
- ``StatusCode``
- ``Version``

### Headers

- ``HeaderMap``
- ``HeaderName``
- ``HeaderValue``

### URIs

- ``URI``

### Errors

- ``HTTPError``
- ``URIErrorKind``
