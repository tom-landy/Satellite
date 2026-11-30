// Offline checks for FeedKit against the fixtures in tools/feedtest/fixtures.
// Runs in CI on every push, and on Linux too:
//   swiftc Satellite/FeedKit/*.swift tools/feedtest/main.swift -o /tmp/feedtest
//   /tmp/feedtest tools/feedtest/fixtures
import Foundation

let dir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "tools/feedtest/fixtures")
var failures = 0
var checks = 0

func check(_ condition: @autoclosure () -> Bool, _ message: String, line: Int = #line) {
    checks += 1
    if !condition() {
        failures += 1
        print("FAIL (line \(line)): \(message)")
    }
}

func load(_ name: String, url: String) -> ParsedFeed? {
    do {
        let data = try Data(contentsOf: dir.appendingPathComponent(name))
        return try FeedParser.parse(data, url: URL(string: url))
    } catch {
        failures += 1
        print("FAIL: \(name) did not parse: \(error)")
        return nil
    }
}

func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

// RSS 2.0
if let feed = load("rss.xml", url: "https://blog.example.com/feed") {
    check(feed.title == "Sample & Co Blog", "rss title: \(feed.title)")
    check(feed.siteURL?.absoluteString == "https://blog.example.com/", "rss site: \(String(describing: feed.siteURL))")
    check(feed.iconURL?.absoluteString == "https://blog.example.com/icon.png", "rss icon")
    check(feed.items.count == 3, "rss item count: \(feed.items.count)")
    if feed.items.count == 3 {
        let a = feed.items[0], b = feed.items[1], c = feed.items[2]
        check(a.id == "post-1", "rss guid: \(a.id)")
        check(a.title == "First post ’s title", "rss numeric entity in title: \(a.title)")
        check(a.link?.absoluteString == "https://blog.example.com/2026/11/first-post", "rss relative link: \(String(describing: a.link))")
        check(a.author == "Jane Writer", "rss dc:creator: \(a.author)")
        check(a.published == date("2026-11-24T09:30:00Z"), "rss pubDate: \(String(describing: a.published))")
        check(a.contentHTML.contains("<b>world</b>"), "rss content:encoded kept as HTML: \(a.contentHTML)")
        check(a.summaryHTML == "A short summary.", "rss description: \(a.summaryHTML)")
        check(a.imageURL?.absoluteString == "https://blog.example.com/images/hero.jpg", "rss image from content: \(String(describing: a.imageURL))")
        check(a.wordCount == 5, "rss word count: \(a.wordCount)")
        check(b.id == "https://blog.example.com/2026/11/second", "rss id falls back to link: \(b.id)")
        check(b.author == "Jane Writer", "rss author email form: \(b.author)")
        check(b.published == date("2026-11-23T18:00:00Z"), "rss GMT date")
        check(b.summaryHTML == "<p>Escaped <em>HTML</em> summary</p>", "rss escaped description: \(b.summaryHTML)")
        check(b.audioURL?.absoluteString == "https://blog.example.com/a.mp3", "rss audio enclosure")
        check(b.imageURL?.absoluteString == "https://blog.example.com/thumb.jpg", "rss media:thumbnail")
        check(b.excerpt == "Escaped HTML summary", "rss excerpt: \(b.excerpt)")
        check(c.summaryHTML.contains("<a href=\"https://x.example/?a=1&amp;b=2\">link</a>"), "rss raw markup rebuilt: \(c.summaryHTML)")
        check(c.summaryHTML.contains("&amp; text"), "rss raw markup text escaped: \(c.summaryHTML)")
        check(c.published == date("2026-11-22T08:00:00Z"), "rss UT date: \(String(describing: c.published))")
    }
}

// Atom
if let feed = load("atom.xml", url: "https://atom.example.org/feed.atom") {
    check(feed.title == "Atom & Friends", "atom html title: \(feed.title)")
    check(feed.siteURL?.absoluteString == "https://atom.example.org/", "atom site: \(String(describing: feed.siteURL))")
    check(feed.iconURL?.absoluteString == "https://atom.example.org/favicon.png", "atom relative icon: \(String(describing: feed.iconURL))")
    check(feed.items.count == 2, "atom entries: \(feed.items.count)")
    if feed.items.count == 2 {
        let a = feed.items[0], b = feed.items[1]
        check(a.id == "tag:atom.example.org,2026:1", "atom id")
        check(a.link?.absoluteString == "https://atom.example.org/posts/xhtml", "atom alternate link: \(String(describing: a.link))")
        check(a.author == "Alex Atom", "atom author: \(a.author)")
        check(abs((a.published ?? .distantPast).timeIntervalSince(date("2026-11-24T07:15:30Z"))) < 1, "atom fractional date: \(String(describing: a.published))")
        check(a.contentHTML.contains("<a href=\"/rel\">relative link</a>"), "atom xhtml rebuilt: \(a.contentHTML)")
        check(a.contentHTML.contains("3 &lt; 4"), "atom xhtml text escaped: \(a.contentHTML)")
        check(a.contentHTML.contains("<br>") && !a.contentHTML.contains("</br>"), "atom void elements: \(a.contentHTML)")
        check(a.imageURL?.absoluteString == "https://atom.example.org/pic.png", "atom image from content")
        check(b.published == nil && b.date == date("2026-11-23T09:00:00Z"), "atom updated as date")
        check(b.summaryHTML == "<p>Summary only</p>" && b.bodyHTML == b.summaryHTML, "atom summary: \(b.summaryHTML)")
    }
}

// RSS 1.0
if let feed = load("rdf.xml", url: "https://rdf.example.net/index.rdf") {
    check(feed.title == "RDF Site", "rdf title")
    check(feed.items.count == 1 && feed.items.first?.id == "https://rdf.example.net/one", "rdf item about")
    check(feed.items.first?.published == date("2026-11-20T12:00:00Z"), "rdf dc:date")
}

// JSON Feed
if let feed = load("feed.json", url: "https://json.example.com/feed.json") {
    check(feed.title == "JSON Feed Blog", "json title")
    check(feed.items.count == 2, "json items")
    if feed.items.count == 2 {
        check(feed.items[0].id == "42", "json numeric id")
        check(feed.items[0].author == "Jo Json", "json feed author")
        check(feed.items[0].published == date("2026-11-24T15:00:00Z"), "json date")
        check(feed.items[1].contentHTML == "<p>Line one</p><p>Line two &amp; more</p>", "json content_text: \(feed.items[1].contentHTML)")
        check(feed.items[1].title == "Line one Line two & more", "json title from text: \(feed.items[1].title)")
    }
}

// A feed with an HTML entity XML doesn't know keeps what came before it.
if let feed = load("broken.xml", url: "https://broken.example/rss") {
    check(feed.items.count >= 1 && feed.items[0].title == "Good item", "broken feed keeps early items: \(feed.items.map(\.title))")
}

// Not a feed
do {
    _ = try FeedParser.parse(try Data(contentsOf: dir.appendingPathComponent("page.html")))
    check(false, "HTML page should not parse as a feed")
} catch {
    check(true, "")
}

// Discovery from a page's <link> tags
if let html = try? String(contentsOf: dir.appendingPathComponent("page.html"), encoding: .utf8) {
    let found = FeedDiscovery.links(inHTML: html, base: URL(string: "https://example.com/blog/")!)
    check(found.map(\.url.absoluteString) == ["https://example.com/feed/", "https://example.com/atom.xml"], "discovery: \(found)")
    check(found.first?.title == "Example » Feed", "discovery title: \(found.first?.title ?? "")")
    check(found.last?.title == "Example & Site", "discovery falls back to page title: \(found.last?.title ?? "")")
}
check(FeedDiscovery.links(inHTML: "<title>Six Colors</title><link rel=\"alternate\" type=\"application/rss+xml\" title=\"RSS\" href=\"/feed\">",
                          base: URL(string: "https://sixcolors.com/")!).first?.title == "Six Colors", "generic link title uses page title")
check(FeedDiscovery.normalise("daringfireball.net")?.absoluteString == "https://daringfireball.net", "normalise bare host")
check(FeedDiscovery.normalise("feed://example.com/rss")?.absoluteString == "https://example.com/rss", "normalise feed://")
check(FeedDiscovery.normalise("not a url") == nil, "normalise rejects junk")

// OPML
if let data = try? Data(contentsOf: dir.appendingPathComponent("subs.opml")), let feeds = try? OPML.parse(data) {
    check(feeds.map(\.url.absoluteString) == ["https://a.example/feed", "https://b.example/rss"], "opml feeds: \(feeds)")
    check(feeds.first?.title == "A Blog", "opml title")
    let round = try? OPML.parse(Data(OPML.export(feeds.map { ($0.title, $0.url) }, title: "Test").utf8))
    check(round == feeds, "opml export round trip")
} else {
    check(false, "opml parse")
}

// Text helpers
check("Tom &amp; Jerry&#x2019;s &unknown; &#169;".decodingHTMLEntities == "Tom & Jerry’s &unknown; ©", "entities")
check("<p>One</p><p>Two<br>Three</p><script>x()</script>".htmlPlainText == "One\nTwo\nThree", "plain text: \("<p>One</p><p>Two<br>Three</p>".htmlPlainText)")
check(HTMLText.excerpt(fromPlainText: "one two three four", limit: 9) == "one two…", "excerpt")
check(HTMLText.firstImage(in: "<img src=\"p.gif\" width=\"1\" height=\"1\"><img alt='x' src='data:abc'><img src=\"/a.jpg\">",
                          base: URL(string: "https://s.example/post/"))?.absoluteString == "https://s.example/a.jpg", "first image skips pixels")
check(FeedDates.parse("Tue, 5 Nov 2024 10:00:00 +0000") == date("2024-11-05T10:00:00Z"), "single digit day")
check(FeedDates.parse("Tue, 05 Nov 2024 10:00:00 EST") == date("2024-11-05T15:00:00Z"), "named zone")
check(FeedDates.parse("05 Nov 2024 10:00:00 EST") == date("2024-11-05T15:00:00Z"), "no weekday named zone")
check(FeedDates.parse("2024-11-05") == date("2024-11-05T00:00:00Z"), "date only")

// Regression tests: angle brackets in titles, Atom text escaping, feed-level author, nested <source>, non-HTTP links
check("Swift Array<Int> vs Set<Int>".htmlInlineText == "Swift Array<Int> vs Set<Int>", "angle brackets in generic title")
check("Why x < y and y > z".htmlInlineText == "Why x < y and y > z", "inequalities in title")
check("<em>Hello</em> &amp; <b>world</b>".htmlInlineText == "Hello & world", "inline HTML tags still stripped from title")

do {
    let atomXML = """
    <?xml version="1.0" encoding="utf-8"?>
    <feed xmlns="http://www.w3.org/2005/Atom">
      <title>Code Notes</title>
      <author><name>Ada Lovelace</name></author>
      <entry>
        <id>e1</id>
        <title>Using Array&lt;Int&gt; when x &lt; y and y &gt; z</title>
        <link href="javascript:alert(1)"/>
        <updated>2026-11-24T12:00:00Z</updated>
        <source><title>Other</title><updated>2020-01-01T00:00:00Z</updated></source>
        <summary>Compare Array&lt;Int&gt; &amp; Set&lt;Int&gt;</summary>
      </entry>
    </feed>
    """
    let parsed = try FeedParser.parse(Data(atomXML.utf8), url: URL(string: "https://code.example/atom.xml"))
    check(parsed.items.count == 1, "atom regression item count")
    if let item = parsed.items.first {
        check(item.title == "Using Array<Int> when x < y and y > z", "atom angle bracket title: \(item.title)")
        check(item.author == "Ada Lovelace", "atom feed-level author inherited: \(item.author)")
        check(item.link == nil, "non-http link rejected: \(String(describing: item.link))")
        check(item.date == date("2026-11-24T12:00:00Z"), "nested <source><updated> ignored: \(String(describing: item.date))")
        check(item.summaryHTML.contains("Array&lt;Int&gt;"), "atom type=text escaped: \(item.summaryHTML)")
    }
} catch {
    check(false, "atom regression threw: \(error)")
}

// JSON Feed: malformed attachment does not drop the feed; multi-paragraph summary formatted
do {
    let json = """
    {
      "version": "https://jsonfeed.org/version/1.1",
      "title": "Resilient",
      "items": [{
        "id": "1",
        "title": "Post",
        "url": "https://json.example/post 1",
        "summary": "Para one\\n\\nPara two",
        "attachments": [{"mime_type": "audio/mpeg"}]
      }]
    }
    """
    let parsed = try FeedParser.parse(Data(json.utf8), url: URL(string: "https://json.example/feed.json"))
    check(parsed.items.count == 1, "json malformed attachment resilience")
    check(parsed.items.first?.link?.absoluteString == "https://json.example/post%201", "json url encoding: \(String(describing: parsed.items.first?.link))")
    check(parsed.items.first?.summaryHTML == "<p>Para one</p><p>Para two</p>", "json summary paragraphs: \(parsed.items.first?.summaryHTML ?? "")")
} catch {
    check(false, "json regression threw: \(error)")
}

// Discovery: WordPress wp-json links ignored, scheme validation, case-insensitive FEED://
let wpHTML = """
<title>WP Blog</title>
<link rel="alternate" type="application/rss+xml" title="RSS" href="/feed/">
<link rel="alternate" type="application/json" href="https://wp.example/wp-json/wp/v2/posts/1">
"""
let wpFound = FeedDiscovery.links(inHTML: wpHTML, base: URL(string: "https://wp.example/")!)
check(wpFound.map(\.url.absoluteString) == ["https://wp.example/feed/"], "discovery skips wp-json: \(wpFound)")
check(FeedDiscovery.links(inHTML: wpHTML, base: URL(string: "https://wp.example/")!, includeGenericTypes: true).isEmpty, "generic discovery skips wp-json")
check(FeedDiscovery.normalise("FEED://example.com/rss")?.absoluteString == "https://example.com/rss", "normalise uppercase FEED://")
check(FeedDiscovery.normalise("file://example.com/etc/passwd") == nil, "normalise rejects file://")
check(FeedDiscovery.normalise("javascript://example.com/%0aalert(1)") == nil, "normalise rejects javascript://")

// OPML: empty title="" falls back to text
let emptyTitleOPML = """
<?xml version="1.0" encoding="UTF-8"?>
<opml version="2.0"><body>
  <outline text="Fallback Name" title="" xmlUrl="https://fb.example/feed"/>
</body></opml>
"""
if let feeds = try? OPML.parse(Data(emptyTitleOPML.utf8)) {
    check(feeds.first?.title == "Fallback Name", "opml empty title falls back to text: \(feeds.first?.title ?? "")")
} else {
    check(false, "opml empty title parse")
}

// Atom xml:base inheritance preserves nested article paths
do {
    let xmlBaseAtom = """
    <?xml version="1.0" encoding="utf-8"?>
    <feed xmlns="http://www.w3.org/2005/Atom" xml:base="https://example.com/blog/">
      <title>Base Blog</title>
      <entry xml:base="2026/">
        <id>e-base-1</id>
        <title>Nested Post</title>
        <link rel="alternate" href="post-1"/>
      </entry>
      <entry>
        <id>e-base-2</id>
        <title>Direct Post</title>
        <link rel="alternate" href="about"/>
      </entry>
    </feed>
    """
    let parsed = try FeedParser.parse(Data(xmlBaseAtom.utf8), url: URL(string: "https://example.com/atom.xml"))
    check(parsed.items.count == 2, "xml:base atom item count: \(parsed.items.count)")
    if parsed.items.count == 2 {
        check(parsed.items[0].link?.absoluteString == "https://example.com/blog/2026/post-1",
              "xml:base nested entry link: \(String(describing: parsed.items[0].link))")
        check(parsed.items[1].link?.absoluteString == "https://example.com/blog/about",
              "xml:base inherited feed link: \(String(describing: parsed.items[1].link))")
    }
} catch {
    check(false, "xml:base atom threw: \(error)")
}

// Off-domain RSS without xml:base still resolves relative item links against channel <link>
do {
    let offDomainRSS = """
    <?xml version="1.0" encoding="utf-8"?>
    <rss version="2.0"><channel>
      <title>Off Domain</title>
      <link>https://site.example/</link>
      <item><title>Post</title><link>/2026/post</link></item>
    </channel></rss>
    """
    let parsed = try FeedParser.parse(Data(offDomainRSS.utf8), url: URL(string: "https://feeds.feedburner.example/offdomain"))
    check(parsed.items.first?.link?.absoluteString == "https://site.example/2026/post",
          "off-domain rss relative link: \(String(describing: parsed.items.first?.link))")
} catch {
    check(false, "off-domain rss threw: \(error)")
}

// Malformed JSON Feed entry (numeric title, bogus item, wrong-typed arrays) does not hide valid entries
do {
    let mixedJSON = """
    {
      "version": "https://jsonfeed.org/version/1.1",
      "title": "Mixed",
      "items": [
        {"id": "1", "title": 2026, "url": "https://json.example/2026"},
        "completely-broken-entry",
        {"id": "2", "title": "Bad arrays", "authors": "not-an-array", "attachments": 99},
        {"id": "3", "title": "Valid entry", "url": "https://json.example/valid"}
      ]
    }
    """
    let parsed = try FeedParser.parse(Data(mixedJSON.utf8), url: URL(string: "https://json.example/feed.json"))
    check(parsed.items.count == 3, "malformed json entry skipped cleanly: \(parsed.items.count)")
    check(parsed.items.map(\.title) == ["2026", "Bad arrays", "Valid entry"],
          "malformed json titles preserved: \(parsed.items.map(\.title))")
} catch {
    check(false, "mixed json feed threw: \(error)")
}

// Unrelated XML containing a nested <channel> element is rejected as not a feed
do {
    let catalogXML = """
    <?xml version="1.0" encoding="utf-8"?>
    <catalog>
      <channel><title>Not RSS</title></channel>
    </catalog>
    """
    _ = try FeedParser.parse(Data(catalogXML.utf8), url: URL(string: "https://catalog.example/data.xml"))
    check(false, "unrelated XML with nested <channel> should throw notAFeed")
} catch let error as FeedError {
    check(error == .notAFeed, "unrelated XML threw expected notAFeed: \(error)")
} catch {
    check(false, "unrelated XML threw unexpected error: \(error)")
}

// Fallback discovery preserves explicit nonstandard ports
do {
    let portRSS = Data("""
    <?xml version="1.0" encoding="utf-8"?>
    <rss version="2.0"><channel>
      <title>Local Port Blog</title>
      <item><title>Hello Port</title><link>/post</link></item>
    </channel></rss>
    """.utf8)
    let pageHTML = Data("<html><head><title>Local</title></head><body>Hi</body></html>".utf8)
    let found = try await FeedDiscovery.discover("http://localhost:8080/blog") { url in
        if url.absoluteString == "http://localhost:8080/blog" {
            return (pageHTML, url)
        }
        if url.absoluteString == "http://localhost:8080/feed" {
            return (portRSS, url)
        }
        throw FeedError.http(404)
    }
    check(found.first?.url.absoluteString == "http://localhost:8080/feed",
          "discovery preserves explicit port: \(found.map(\.url.absoluteString))")
    let parsed = try FeedParser.parse(portRSS, url: URL(string: "http://localhost:8080/feed"))
    check(parsed.siteURL?.absoluteString == "http://localhost:8080/",
          "siteURL fallback preserves explicit port: \(String(describing: parsed.siteURL))")
    check(parsed.items.first?.link?.absoluteString == "http://localhost:8080/post",
          "relative item link preserves explicit port: \(String(describing: parsed.items.first?.link))")
} catch {
    check(false, "explicit port discovery threw: \(error)")
}

print("\(checks - failures)/\(checks) checks passed")
exit(failures == 0 ? 0 : 1)
