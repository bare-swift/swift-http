// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// A multimap from header names to values.
///
/// Each name can hold several values, kept in the order they were added.
/// Iterating yields `(name, value)` pairs, all the values of one name
/// together, names in the order they were first added. Removing a name
/// moves the most recently added name into its place, as the Rust crate does.
///
/// ```swift
/// var headers = HeaderMap()
/// headers.insert(HeaderValue(static: "text/plain"), for: .contentType)
/// headers.append(HeaderValue(static: "a=1"), for: .setCookie)
/// headers.append(HeaderValue(static: "b=2"), for: .setCookie)
/// headers[.contentType]          // "text/plain"
/// headers.values(for: .setCookie) // ["a=1", "b=2"]
/// ```
///
/// A map holds at most ``maxNames`` distinct names. The trapping methods
/// (``insert(_:for:)``, ``append(_:for:)``) stop the program past that
/// limit; the `try` forms throw `HTTPError.maxSizeReached` instead.
public struct HeaderMap<Value> {
    /// The largest number of distinct names, and the largest table size.
    public static var maxNames: Int { 1 << 15 }

    @usableFromInline
    struct Entry {
        @usableFromInline var name: HeaderName
        @usableFromInline var values: [Value]

        @usableFromInline
        init(name: HeaderName, values: [Value]) {
            self.name = name
            self.values = values
        }
    }

    // Inlinable reads (iteration, lookup) let callers in other modules
    // specialize for their `Value` instead of resolving generic metadata on
    // every call: about 100 lookups per request in swift-http1's client path.
    @usableFromInline var entries: [Entry] = []
    @usableFromInline var index: [HeaderName: Int] = [:]
    /// The size of the Rust crate's index table, kept so ``capacity`` and
    /// the overflow points match it.
    @usableFromInline var rawCapacity = 0
    @usableFromInline var storedCount = 0
    /// The total number of values.
    @inlinable public var count: Int { storedCount }

    /// Creates an empty map without allocating.
    public init() {}

    /// Creates an empty map with room for `capacity` names.
    ///
    /// Throws `HTTPError.maxSizeReached` if the table needed is larger than
    /// ``maxNames``.
    public init(minimumCapacity capacity: Int) throws(HTTPError) {
        guard capacity > 0 else { return }
        let raw = try Self.tableSize(for: capacity)
        rawCapacity = raw
        entries.reserveCapacity(Self.usable(raw))
        index.reserveCapacity(Self.usable(raw))
    }

    /// The number of distinct names.
    public var namesCount: Int { entries.count }

    /// `true` when the map holds no values.
    @inlinable public var isEmpty: Bool { entries.isEmpty }

    /// How many names the map can hold before it grows.
    @inlinable public var capacity: Int { Self.usable(rawCapacity) }

    /// Makes room for `additional` more names. Throws
    /// `HTTPError.maxSizeReached` if that exceeds ``maxNames``.
    public mutating func reserve(_ additional: Int) throws(HTTPError) {
        let (wanted, overflow) = entries.count.addingReportingOverflow(additional)
        guard !overflow else { throw .maxSizeReached }
        let (raw, overflow2) = wanted.addingReportingOverflow(wanted / 3)
        guard !overflow2 else { throw .maxSizeReached }
        if raw > rawCapacity {
            let size = try Self.nextPowerOfTwo(raw)
            guard size <= Self.maxNames else { throw .maxSizeReached }
            rawCapacity = size
            entries.reserveCapacity(Self.usable(size))
            index.reserveCapacity(Self.usable(size))
        }
    }

    /// Removes every name and value, keeping the allocated capacity.
    public mutating func removeAll() {
        entries.removeAll(keepingCapacity: true)
        index.removeAll(keepingCapacity: true)
        storedCount = 0
    }

    // MARK: Reading

    /// The first value for `name`, if any.
    @inlinable public subscript(name: HeaderName) -> Value? {
        index[name].map { entries[$0].values[0] }
    }

    /// The first value for `name`, if any. A string that is not a valid
    /// header name finds nothing.
    public subscript(name: String) -> Value? {
        guard let parsed = try? HeaderName(name) else { return nil }
        return self[parsed]
    }

    /// Every value for `name`, in the order they were added.
    @inlinable public func values(for name: HeaderName) -> [Value] {
        index[name].map { entries[$0].values } ?? []
    }

    /// Every value for `name`, in the order they were added.
    public func values(for name: String) -> [Value] {
        guard let parsed = try? HeaderName(name) else { return [] }
        return values(for: parsed)
    }

    /// `true` if `name` has at least one value.
    @inlinable public func contains(_ name: HeaderName) -> Bool { index[name] != nil }

    /// `true` if `name` has at least one value.
    public func contains(_ name: String) -> Bool {
        guard let parsed = try? HeaderName(name) else { return false }
        return contains(parsed)
    }

    /// The distinct names, in map order.
    public var names: [HeaderName] { entries.map(\.name) }

    /// Every value, grouped by name, in map order.
    public var allValues: [Value] { entries.flatMap(\.values) }

    // MARK: Writing

    /// Replaces every value for `name` with `value` and returns the previous
    /// first value. Traps if a new name would exceed ``maxNames``.
    @discardableResult
    public mutating func insert(_ value: Value, for name: HeaderName) -> Value? {
        do {
            return try tryInsert(value, for: name)
        } catch {
            preconditionFailure("HeaderMap size overflows maxNames")
        }
    }

    /// Replaces every value for `name` with `value` and returns the previous
    /// first value.
    @discardableResult
    public mutating func tryInsert(_ value: Value, for name: HeaderName) throws(HTTPError) -> Value? {
        if let position = index[name] {
            let old = entries[position].values
            entries[position].values = [value]
            storedCount -= old.count - 1
            return old[0]
        }
        try addName(name, value)
        return nil
    }

    /// Adds `value` after any existing values for `name`. Returns `true` if
    /// `name` already had values. Traps if a new name would exceed ``maxNames``.
    @discardableResult
    public mutating func append(_ value: Value, for name: HeaderName) -> Bool {
        do {
            return try tryAppend(value, for: name)
        } catch {
            preconditionFailure("HeaderMap size overflows maxNames")
        }
    }

    /// Adds `value` after any existing values for `name`. Returns `true` if
    /// `name` already had values.
    @discardableResult
    @inlinable
    public mutating func tryAppend(_ value: Value, for name: HeaderName) throws(HTTPError) -> Bool {
        if let position = index[name] {
            entries[position].values.append(value)
            storedCount += 1
            return true
        }
        try addName(name, value)
        return false
    }

    /// Replaces every value for `name` with `value` and returns all the
    /// previous values. The name must already be present; otherwise this
    /// adds it and returns an empty array.
    @discardableResult
    public mutating func replaceValues(for name: HeaderName, with value: Value) -> [Value] {
        guard let position = index[name] else {
            insert(value, for: name)
            return []
        }
        let old = entries[position].values
        entries[position].values = [value]
        storedCount -= old.count - 1
        return old
    }

    /// Removes `name` and returns its first value, discarding the others.
    @discardableResult
    public mutating func remove(_ name: HeaderName) -> Value? {
        removeValues(for: name).first
    }

    /// Removes `name` and returns its first value, discarding the others.
    @discardableResult
    public mutating func remove(_ name: String) -> Value? {
        guard let parsed = try? HeaderName(name) else { return nil }
        return remove(parsed)
    }

    /// Removes `name` and returns all its values.
    @discardableResult
    public mutating func removeValues(for name: HeaderName) -> [Value] {
        guard let position = index.removeValue(forKey: name) else { return [] }
        let removed = entries[position].values
        storedCount -= removed.count
        let last = entries.count - 1
        if position != last {
            entries.swapAt(position, last)
            index[entries[position].name] = position
        }
        entries.removeLast()
        return removed
    }

    /// Keeps only the values for which `keep` returns `true`. `keep` may
    /// change each value it sees. Every value is visited exactly once.
    public mutating func retain<E: Error>(
        _ keep: (HeaderName, inout Value) throws(E) -> Bool
    ) throws(E) {
        var position = 0
        defer { rebuild() }
        while position < entries.count {
            let name = entries[position].name
            var kept: [Value] = []
            var values = entries[position].values
            var cursor = 0
            do {
                while cursor < values.count {
                    if try keep(name, &values[cursor]) { kept.append(values[cursor]) }
                    cursor += 1
                }
            } catch {
                // Keep the value that threw and every value not visited yet.
                entries[position].values = kept + values[cursor...]
                throw error
            }
            entries[position].values = kept
            position += 1
        }
    }

    /// Removes and returns every value. A name appears with its first value
    /// only; later values of the same name come with `nil`, as in the Rust
    /// crate's `drain`.
    public mutating func drain() -> [(name: HeaderName?, value: Value)] {
        var out: [(name: HeaderName?, value: Value)] = []
        out.reserveCapacity(count)
        for entry in entries {
            for (offset, value) in entry.values.enumerated() {
                out.append((offset == 0 ? entry.name : nil, value))
            }
        }
        removeAll()
        return out
    }

    /// Appends pairs in which a `nil` name means "the same name as the
    /// previous pair", the shape ``drain()`` returns. The first pair must
    /// have a name.
    public mutating func append(contentsOf pairs: some Sequence<(HeaderName?, Value)>) {
        var current: HeaderName?
        for (name, value) in pairs {
            if let name {
                current = name
                insert(value, for: name)
            } else {
                guard let current else { preconditionFailure("first pair must have a name") }
                append(value, for: current)
            }
        }
    }

    // MARK: Internals

    @inlinable
    mutating func addName(_ name: HeaderName, _ value: Value) throws(HTTPError) {
        guard entries.count < Self.maxNames else { throw .maxSizeReached }
        if entries.count == capacity {
            let grown = rawCapacity == 0 ? 8 : rawCapacity << 1
            guard grown <= Self.maxNames else { throw .maxSizeReached }
            rawCapacity = grown
        }
        index[name] = entries.count
        entries.append(Entry(name: name, values: [value]))
        storedCount += 1
    }

    /// Drops names left with no values and re-indexes, preserving order.
    private mutating func rebuild() {
        entries.removeAll { $0.values.isEmpty }
        index.removeAll(keepingCapacity: true)
        storedCount = 0
        for (position, entry) in entries.enumerated() {
            index[entry.name] = position
            storedCount += entry.values.count
        }
    }

    @inlinable static func usable(_ raw: Int) -> Int { raw - raw / 4 }

    static func tableSize(for capacity: Int) throws(HTTPError) -> Int {
        let (raw, overflow) = capacity.addingReportingOverflow(capacity / 3)
        guard !overflow else { throw .maxSizeReached }
        let size = try nextPowerOfTwo(raw)
        guard size <= maxNames else { throw .maxSizeReached }
        return size
    }

    static func nextPowerOfTwo(_ n: Int) throws(HTTPError) -> Int {
        if n <= 1 { return 1 }
        let shift = Int.bitWidth - (n - 1).leadingZeroBitCount
        guard shift < Int.bitWidth - 1 else { throw .maxSizeReached }
        return 1 << shift
    }
}

extension HeaderMap: Sequence {
    /// Iterates `(name, value)` pairs, grouped by name, in map order.
    public struct Iterator: IteratorProtocol {
        @usableFromInline let entries: [Entry]
        @usableFromInline var entry = 0
        @usableFromInline var value = 0

        @inlinable init(entries: [Entry]) { self.entries = entries }

        @inlinable public mutating func next() -> (name: HeaderName, value: Value)? {
            while entry < entries.count {
                let values = entries[entry].values
                if value < values.count {
                    defer { value += 1 }
                    return (entries[entry].name, values[value])
                }
                entry += 1
                value = 0
            }
            return nil
        }
    }

    @inlinable public func makeIterator() -> Iterator { Iterator(entries: entries) }

    public var underestimatedCount: Int { count }
}

extension HeaderMap: ExpressibleByDictionaryLiteral {
    /// Creates a map from pairs, appending repeated names in order.
    public init(dictionaryLiteral elements: (HeaderName, Value)...) {
        self.init(elements)
    }
}

extension HeaderMap {
    /// Creates a map from pairs, appending repeated names in order.
    public init(_ pairs: some Sequence<(HeaderName, Value)>) {
        self.init()
        for (name, value) in pairs { append(value, for: name) }
    }
}

extension HeaderMap: Equatable where Value: Equatable {
    /// Two maps are equal when every name has the same values in the same
    /// order. The order of names does not matter.
    public static func == (lhs: HeaderMap, rhs: HeaderMap) -> Bool {
        guard lhs.count == rhs.count, lhs.namesCount == rhs.namesCount else { return false }
        return lhs.entries.allSatisfy { rhs.values(for: $0.name) == $0.values }
    }
}

extension HeaderMap: Sendable where Value: Sendable {}
extension HeaderMap.Entry: Sendable where Value: Sendable {}
extension HeaderMap.Iterator: Sendable where Value: Sendable {}

extension HeaderMap: CustomStringConvertible {
    public var description: String {
        "[" + map { "\($0.name): \($0.value)" }.joined(separator: ", ") + "]"
    }
}

extension HeaderMap where Value == HeaderValue {
    /// The first value for `name` as a string, if it is present and visible ASCII.
    public func string(for name: HeaderName) -> String? {
        try? self[name]?.string()
    }
}
