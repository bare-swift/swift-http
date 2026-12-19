// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// The head of a request: everything except the body.
public struct RequestHead: Sendable, Equatable {
    public var method: Method
    public var uri: URI
    public var version: Version
    public var headers: HeaderMap<HeaderValue>

    /// A `GET /` HTTP/1.1 request head with no headers.
    public init(
        method: Method = .get,
        uri: URI = URI(),
        version: Version = .http11,
        headers: HeaderMap<HeaderValue> = HeaderMap()
    ) {
        self.method = method
        self.uri = uri
        self.version = version
        self.headers = headers
    }
}

/// The head of a response: everything except the body.
public struct ResponseHead: Sendable, Equatable {
    public var status: StatusCode
    public var version: Version
    public var headers: HeaderMap<HeaderValue>

    /// A `200 OK` HTTP/1.1 response head with no headers.
    public init(
        status: StatusCode = .ok,
        version: Version = .http11,
        headers: HeaderMap<HeaderValue> = HeaderMap()
    ) {
        self.status = status
        self.version = version
        self.headers = headers
    }
}

/// An HTTP request: a head and a body of any type.
public struct Request<Body> {
    public var head: RequestHead
    public var body: Body

    public init(head: RequestHead = RequestHead(), body: Body) {
        self.head = head
        self.body = body
    }

    public var method: Method {
        get { head.method }
        set { head.method = newValue }
    }

    public var uri: URI {
        get { head.uri }
        set { head.uri = newValue }
    }

    public var version: Version {
        get { head.version }
        set { head.version = newValue }
    }

    public var headers: HeaderMap<HeaderValue> {
        get { head.headers }
        _modify { yield &head.headers }
        set { head.headers = newValue }
    }

    /// The same request with its body transformed.
    public func map<NewBody, E: Error>(_ transform: (Body) throws(E) -> NewBody) throws(E) -> Request<NewBody> {
        Request<NewBody>(head: head, body: try transform(body))
    }
}

/// An HTTP response: a head and a body of any type.
public struct Response<Body> {
    public var head: ResponseHead
    public var body: Body

    public init(head: ResponseHead = ResponseHead(), body: Body) {
        self.head = head
        self.body = body
    }

    public var status: StatusCode {
        get { head.status }
        set { head.status = newValue }
    }

    public var version: Version {
        get { head.version }
        set { head.version = newValue }
    }

    public var headers: HeaderMap<HeaderValue> {
        get { head.headers }
        _modify { yield &head.headers }
        set { head.headers = newValue }
    }

    /// The same response with its body transformed.
    public func map<NewBody, E: Error>(_ transform: (Body) throws(E) -> NewBody) throws(E) -> Response<NewBody> {
        Response<NewBody>(head: head, body: try transform(body))
    }
}

extension Request: Sendable where Body: Sendable {}
extension Request: Equatable where Body: Equatable {}
extension Response: Sendable where Body: Sendable {}
extension Response: Equatable where Body: Equatable {}
