import Foundation

/// Websites the user types in, such as "youtube.com".
///
/// Apple's picker only lists websites Safari has already reported, and has no box to type one in. So a trip also
/// keeps a list of domains, which the app blocks with Apple's web filter while the trip runs. The filter takes at
/// most ``maximum`` domains at once.
public enum Websites {
    /// Apple's web filter blocks at most 50 domains at once.
    public static let maximum = 50

    /// The domain in what the user typed or pasted: "youtube.com" from "https://www.YouTube.com/watch?v=1".
    ///
    /// Lowercased, without the scheme, user name, port, path, query, trailing dot or a leading "www.". Nil if what's
    /// left isn't a domain: at least two parts made of ASCII letters, digits and inner hyphens, ending in letters
    /// (or a punycode "xn--" part). Names in other scripts must be typed in punycode.
    public static func domain(from typed: String) -> String? {
        var host = Substring(typed.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
        if let scheme = host.range(of: "://") {
            host = host[scheme.upperBound...]
        } else if host.hasPrefix("//") {
            host = host.dropFirst(2)
        }
        if let end = host.firstIndex(where: { "/?#\\".contains($0) }) { host = host[..<end] }
        if let at = host.lastIndex(of: "@") { host = host[host.index(after: at)...] }
        if let colon = host.firstIndex(of: ":") { host = host[..<colon] }
        if host.hasSuffix(".") { host = host.dropLast() }
        guard isDomain(host) else { return nil }
        if host.hasPrefix("www."), isDomain(host.dropFirst(4)) { host = host.dropFirst(4) }
        return String(host)
    }

    /// What adding a typed website to a trip's list did.
    public enum Addition: Hashable, Sendable {
        /// The list with the domain added at the end.
        case added([String])
        /// What was typed isn't a domain.
        case notADomain
        /// The list has it already.
        case alreadyThere
        /// The list has ``Websites/maximum`` domains.
        case full
    }

    /// Adds what the user typed to a trip's list, as a domain (see ``domain(from:)``).
    public static func add(_ typed: String, to list: [String]) -> Addition {
        guard let domain = domain(from: typed) else { return .notADomain }
        if list.contains(domain) { return .alreadyThere }
        guard list.count < maximum else { return .full }
        return .added(list + [domain])
    }

    /// A saved list made safe to hand to the web filter: each entry a domain, no repeats, at most ``maximum``,
    /// in the order saved. Entries that aren't domains are dropped.
    public static func cleaned(_ list: [String]) -> [String] {
        var result: [String] = []
        for entry in list {
            guard let domain = domain(from: entry), !result.contains(domain) else { continue }
            result.append(domain)
            if result.count == maximum { break }
        }
        return result
    }

    private static let letters = Set("abcdefghijklmnopqrstuvwxyz")
    private static let allowed = letters.union("0123456789-")

    private static func isDomain(_ host: Substring) -> Bool {
        guard !host.isEmpty, host.count <= 253 else { return false }
        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2 else { return false }
        for label in labels {
            guard (1...63).contains(label.count), label.allSatisfy(allowed.contains),
                  label.first != "-", label.last != "-" else { return false }
        }
        guard let last = labels.last else { return false }
        return last.hasPrefix("xn--") || last.allSatisfy(letters.contains)
    }
}
