# Satellite

By Warhound. Orbit's sibling: a feed reader for iPhone. SwiftUI and SwiftData, iOS 17+, needs Xcode 16 or later (Xcode 26+ for App Store Connect / TestFlight).

This repository (`tom-landy/Satellite`, built from the `review/hardening-fixes` core branch and tracked on `claude/focused-volta-9s1swz`) is the active core codebase for Satellite, deployed automatically to TestFlight via Xcode Cloud.

Screenshots appear in `docs/screenshots` after running Actions → iOS build → Run workflow with screenshots ticked.

## What it does

- One screen. Swipe left for the next article, right to go back. The core feed is **Unread** —
  every unread article from your sources, newest first, regardless of when it was published
  (overnight posts never get hidden under "Yesterday"). Articles stay swipeable during your run so
  swiping back always works. Tap the title in the top bar for optional **Today**, **Yesterday**, or
  **This Week** breakdowns. "3 to go" counts the unread articles after the one on screen.
- The list button shows the same view one line per article (read ones dimmed) with built-in
  search: tap to jump, swipe to mark read or unread, or save. Mark All as Read in the list clears
  the current view; Settings → Mark All as Read clears everything.
- New articles found while you read go straight after the one on screen. Back after half an
  hour or more, you start a fresh run from the first unread article (dropping what you already read).
- Tap the grid button in the top bar for an Orbit-style visual grid of your sources (with unread
  badges, long-press actions, and a toggle to compact list view). Start in seconds with curated
  starter feeds (News, Tech & Apple, Developers, Science & Ideas, Comics & Fun) — one tap to
  follow from Sources → Browse Feeds or the empty screen. Or paste any site's address and
  Satellite finds the feed (RSS, Atom, RSS 1.0 or JSON Feed), filtering out WordPress comments and
  REST API endpoints. Import and export OPML.
- Feeds that only carry a summary: tap the page icon, or turn on Always Load Full Article for the
  source. Satellite fetches the HTML (capped and Content-Type checked) and keeps the text, using
  Mozilla's Readability on the phone with page scripts, iframes and remote assets blocked.
  YouTube and Vimeo embeds turn into clean clickable video cards, and tapping any inline image
  opens a full-screen pinch-to-zoom lightbox. No server.
- Save articles to read again (searchable, kept even if you unfollow the source, and re-attached if
  you follow it again). Share, or open in Safari.
- Checks feeds when opened (if it's been 15 minutes), when you pull down in Sources, and in the
  background (saving progress incrementally). Unchanged feeds cost almost nothing: requests carry
  ETag and Last-Modified.
- Cached site favicons (`apple-touch-icon` / `favicon.ico` fallback) for smooth scrolling.
- Orbit's ten colour themes and appearance choice, with matching app icons; San Francisco or
  New York for article text, at eight sizes on top of the iOS text size (keeping your scroll
  position when you change them).
- Free with every feature included, plus an optional StoreKit 2 Tip Jar in Settings. No tracking
  or data collection ([PRIVACY.md](PRIVACY.md)).

The mark is a dish made from Orbit's own ring: the half opposite Orbit's gap, with the feed dot
exactly where Orbit's satellite sits. All ten themes: `design/icon-themes.png`. The options that
were considered are in `design/logo-options/`.

Not built yet: a share extension ("Follow in Satellite" from Safari), folders, Spotlight, native iPad layout.

## Run on your Mac

    git clone https://github.com/tom-landy/Satellite.git
    cd Satellite
    open Satellite.xcodeproj

Pick an iPhone simulator in the toolbar and press Cmd+R. To see the app full of sample articles,
Product → Scheme → Edit Scheme → Run → Arguments, and add `-demo`.

Running on your iPhone and TestFlight (via Xcode Cloud or GitHub Actions): [docs/DEPLOYING.md](docs/DEPLOYING.md). The bundle ID is
`com.warhound.satellite`, set once as `SATELLITE_BUNDLE_ID` in the project's build settings.

## Layout

    Satellite/
      SatelliteApp.swift     app entry, storage, refresh on open and in the background
      FeedKit/               feed parsing (RSS, Atom, RDF, JSON Feed), discovery, fetching, OPML.
                             Foundation only, so it builds outside the app and can become a
                             package shared with Orbit
      Models/                Source, Article (SwiftData)
      Services/              refresh and merge, the reading run, full-text extraction
      Reader/                the swipe pager, article pages and how they're rendered
      Views/                 sources, curated starter feeds, add, import, settings, welcome, themes and logo
      DemoData.swift         sample articles for screenshots (-demo)
    Satellite-Info.plist     background refresh, OPML file type
    ci_scripts/              Xcode Cloud hooks (FeedKit tests pre-build; TestFlight release notes post-archive)
    design/                  logo template, theme colours, icon renderer
    tools/feedtest/          offline parser tests with fixtures
    tools/feedcheck/         parser and discovery against real feeds
    tools/readability/       Mozilla Readability and the script that embeds it

FeedKit's tests run without Xcode, on a Mac or on Linux:

    swiftc Satellite/FeedKit/*.swift tools/feedtest/main.swift -o /tmp/feedtest && /tmp/feedtest tools/feedtest/fixtures

To change the logo or add a theme: edit `design/logo-template.svg` or `design/themes.json`,
run `node design/render-icons.js` (needs Playwright) to regenerate every app icon, and mirror
the change in `Satellite/Views/AccentTheme.swift` (colours and the in-app `LogoView`).

The Xcode project uses a synchronised folder, so any file added under `Satellite/` is picked up
automatically with no project-file edits.

Version: shown in Settings → About. Run `tools/bump-version.sh` before committing an update
(0.2 → 0.3, build number in step).

Xcode Cloud runs `ci_scripts/ci_post_clone.sh` (FeedKit tests), archives for TestFlight, and
generates "What to Test" release notes via `ci_scripts/ci_post_xcodebuild.sh`.
`.github/workflows/ios.yml` runs the feed tests and builds for the simulator on every push.
Running it by hand can also take screenshots and commit them to `docs/screenshots`.
`.github/workflows/testflight.yml` provides a manual GitHub Actions fallback for TestFlight.
