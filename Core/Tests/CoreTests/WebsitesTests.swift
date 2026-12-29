import Foundation
import Testing
@testable import Core

@Suite("Websites typed in")
struct WebsitesTests {
    @Test func aPlainDomainIsKept() {
        #expect(Websites.domain(from: "youtube.com") == "youtube.com")
        #expect(Websites.domain(from: "news.ycombinator.com") == "news.ycombinator.com")
        #expect(Websites.domain(from: "bbc.co.uk") == "bbc.co.uk")
    }

    @Test func whatPeoplePasteIsCutDownToTheDomain() {
        #expect(Websites.domain(from: "https://www.YouTube.com/watch?v=dQw4w9WgXcQ") == "youtube.com")
        #expect(Websites.domain(from: "  http://reddit.com/r/swift  ") == "reddit.com")
        #expect(Websites.domain(from: "instagram.com/") == "instagram.com")
        #expect(Websites.domain(from: "x.com?ref=1") == "x.com")
        #expect(Websites.domain(from: "example.com#top") == "example.com")
        #expect(Websites.domain(from: "example.com:8080/path") == "example.com")
        #expect(Websites.domain(from: "https://user@example.com") == "example.com")
        #expect(Websites.domain(from: "//cdn.example.com/a.js") == "cdn.example.com")
        #expect(Websites.domain(from: "Example.COM.") == "example.com")
    }

    @Test func wwwIsDroppedUnlessItIsTheWholeName() {
        #expect(Websites.domain(from: "www.facebook.com") == "facebook.com")
        #expect(Websites.domain(from: "www.com") == "www.com")
        #expect(Websites.domain(from: "m.facebook.com") == "m.facebook.com")
    }

    @Test func notADomain() {
        for typed in ["", "   ", "youtube", "localhost", "you tube.com", "-bad.com", "bad-.com", "a..com", ".com",
                      "192.168.1.1", "example.123", "under_score.com", "bücher.de", "https://", "mailto:a@b",
                      String(repeating: "a", count: 64) + ".com"] {
            #expect(Websites.domain(from: typed) == nil, "\(typed)")
        }
    }

    @Test func aLongButValidDomainIsKept() {
        let label = String(repeating: "a", count: 63)
        #expect(Websites.domain(from: "\(label).com") == "\(label).com")
        let tooLong = Array(repeating: label, count: 4).joined(separator: ".") + ".com"
        #expect(Websites.domain(from: tooLong) == nil)
    }

    @Test func punycodeTopLevelDomainsAreFine() {
        #expect(Websites.domain(from: "xn--bcher-kva.de") == "xn--bcher-kva.de")
        #expect(Websites.domain(from: "example.xn--p1ai") == "example.xn--p1ai")
    }

    @Test func addingCleansAndAppends() {
        #expect(Websites.add("https://www.YouTube.com/", to: ["reddit.com"]) == .added(["reddit.com", "youtube.com"]))
    }

    @Test func addingTheSameSiteTwiceSaysSo() {
        #expect(Websites.add("WWW.reddit.com", to: ["reddit.com"]) == .alreadyThere)
    }

    @Test func addingSomethingElseSaysItIsNotADomain() {
        #expect(Websites.add("youtube", to: []) == .notADomain)
    }

    @Test func atMostFifty() {
        let full = (1...Websites.maximum).map { "site\($0).com" }
        #expect(Websites.add("one-more.com", to: full) == .full)
        #expect(Websites.add("site1.com", to: full) == .alreadyThere)
        #expect(Websites.add("one-more.com", to: Array(full.dropLast())) == .added(Array(full.dropLast()) + ["one-more.com"]))
    }

    @Test func aSavedListIsCleanedBeforeUse() {
        let saved = ["YouTube.com", "youtube.com", "not a site", "https://reddit.com/r/x"] + (1...60).map { "s\($0).com" }
        let cleaned = Websites.cleaned(saved)
        #expect(cleaned.prefix(3) == ["youtube.com", "reddit.com", "s1.com"])
        #expect(cleaned.count == Websites.maximum)
    }
}
