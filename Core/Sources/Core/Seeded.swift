/// Small, stable random numbers for things that must look the same every time, such as a stamp's parts
/// or a user's place order. Swift's own shuffling may change between versions, so these don't use it.
public struct SplitMix64: RandomNumberGenerator, Sendable {
    private var state: UInt64

    /// A generator that gives the same numbers every time for `seed`.
    public init(seed: UInt64) {
        state = seed
    }

    /// The next number in the sequence.
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// A number in 0..<bound, from the top bits so it stays even across the range.
    public mutating func next(below bound: Int) -> Int {
        precondition(bound > 0)
        return Int((next() >> 11) % UInt64(bound))
    }

    /// A number in 0..<1.
    public mutating func unit() -> Double {
        Double(next() >> 11) / Double(UInt64(1) << 53)
    }
}

/// Hashes, picks and shuffles that come out the same every time, built on ``SplitMix64``.
public enum Seeded {
    /// 64-bit FNV-1a of the text's UTF-8 bytes.
    public static func hash(_ text: String) -> UInt64 {
        var value: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in text.utf8 {
            value ^= UInt64(byte)
            value = value &* 0x0000_0100_0000_01B3
        }
        return value
    }

    /// One of `items`, the same every time for this key and seed. Nil if there are none.
    public static func element<T>(of items: [T], key: String, seed: UInt64) -> T? {
        guard !items.isEmpty else { return nil }
        var generator = SplitMix64(seed: hash("\(key)#\(seed)"))
        return items[generator.next(below: items.count)]
    }

    /// `items` in a shuffled order that depends only on `seed`.
    ///
    /// Fisher-Yates with ``SplitMix64``, so the same seed always gives the same order.
    public static func shuffled<T>(_ items: [T], seed: UInt64) -> [T] {
        var result = items
        var generator = SplitMix64(seed: seed)
        guard result.count > 1 else { return result }
        for index in stride(from: result.count - 1, to: 0, by: -1) {
            let other = generator.next(below: index + 1)
            result.swapAt(index, other)
        }
        return result
    }
}
