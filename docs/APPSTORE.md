# Satellite: App Store pack

Everything to paste into App Store Connect for Satellite 1.0 (iPhone only, free, optional Tip
Jar). Same layout as Orbit's pack. Bracketed items are yours to fill in. Character counts are
checked against Apple's limits.

---

## 1. App information (App Store Connect → Satellite → App Information)

| Field | Value |
|---|---|
| Name (30 max) | **Satellite - RSS Reader** (22), already set. The Home Screen says Satellite |
| Subtitle (30 max) | **Your feeds, one page at a time** (30) |
| Primary category | **News** |
| Secondary category | **Productivity** |
| Content rights | No third-party content is bundled; the user chooses every feed |
| Copyright | `2026 Warhound` |

Other subtitles considered: "Calm reading, one swipe each" (28), "The web you choose, in pages" (28).

---

## 2. Version text (App Store Connect → Satellite → iOS App 1.0)

**Promotional text** (170 max; can change any time without a new build) · 156

> Follow the sites you love and read them one clean page at a time. Swipe for the next article,
> back to reread. Free, with no account, no ads and no tracking.

**Description** (4,000 max) · about 1,600

> Satellite is a feed reader that gives every article the whole screen. Follow the sites you love,
> then read what's new one clean page at a time: swipe for the next article, swipe back to reread.
>
> ONE SCREEN, ONE ARTICLE
> • Opens on your newest unread article, full screen, with nothing else competing for attention
> • Swipe left for the next, right to go back. "3 to go" tells you how many are left
> • Unread, or just Today, Yesterday or This Week: tap the title to choose
> • A one-line list of everything, with search, when you want an overview
>
> PAGES THAT ARE NICE TO READ
> • Clean text in San Francisco or New York, at the size you like
> • Feeds that only send a summary? Load the full article, cleaned up on your iPhone
> • Videos become simple cards; tap any picture to zoom
> • Save articles to read again, share them or open them in Safari
>
> FOLLOW ANYTHING
> • Start in one tap with hand-picked feeds: news, tech, Apple, developers, science, comics
> • Or paste any site's address and Satellite finds its feed
> • Works with RSS, Atom and JSON Feed
> • Import and export OPML to move from another reader
> • Your sites as a grid of icons with unread counts
>
> QUIET AND QUICK
> • Checks for new articles in the background
> • Sites that haven't changed cost almost nothing to check
> • Light and dark mode, ten colour themes and matching app icons
>
> YOURS
> • No account, no ads, no tracking, no data collected
> • Everything stays on your iPhone. Satellite talks only to the sites you follow
> • Free, with every feature included. An optional tip jar supports independent development
>
> From Warhound, the makers of Orbit.

**Keywords** (100 max, comma separated, no spaces after commas) · 98

> feed,atom,json,opml,news,blog,articles,aggregator,headlines,full text,read later,websites,magazine

Words already in the name and subtitle (satellite, rss, reader, feeds, page) count automatically,
so they're left out. No competitor names: Apple rejects other apps' trademarks in keywords
(guideline 2.3.7).

**What's New**: not shown for a first release. From 1.1 on, two or three plain lines on what changed.

**Support URL**: `https://github.com/tom-landy/Satellite/issues` (public repository, matches
PRIVACY.md's contact line) or [your own page or email link]
**Marketing URL** (optional): leave blank

---

## 3. Privacy

**Privacy Policy URL**:
`https://github.com/tom-landy/Satellite/blob/review/hardening-fixes/PRIVACY.md`

Use the app branch, so edits to `PRIVACY.md` show up. (The old `claude/focused-volta-9s1swz`
link still works but is a frozen copy.) If the branch is ever renamed or deleted, this link
breaks: move it to a branch that will last (`main`) or a hosted page first.

**App Privacy questionnaire** (App Privacy → Get Started):
"Do you or your third-party partners collect data from this app?" → **No, we do not collect data
from this app.** The store then shows **Data Not Collected**. Tips go through Apple's StoreKit, which
doesn't count as you collecting data. The in-app privacy manifest says the same.

---

## 4. Age rating (App Information → Age Rating → Edit)

Apple's 2025–26 questionnaire (bands 4+, 9+, 13+, 16+, 18+). Answer every section fresh: Social Media
(required since September 2026) and Shared Location / Dating and Relationships (from 16 November 2026)
must be answered before submitting.

| Section | Question | Answer |
|---|---|---|
| In-App Controls | Parental Controls | No |
| | Age Assurance | No |
| Capabilities | **Unrestricted Web Access** | **Yes**: any site's articles, links open in-app in Safari |
| | User-Generated Content | No |
| | Social Media (and "disabled for under 13") | No |
| | Messaging and Chat | No |
| | Shared Location | No |
| | Advertising | No (the tip jar isn't advertising) |
| Mature Themes | all | None |
| Medical or Wellness | all | None |
| Sexuality or Nudity | all | None |
| Violence | all | None |
| Chance-Based Activities | Gambling, Simulated Gambling, Contests, Loot Boxes | No |
| | Age Suitability URL | leave blank |

**Result: 16+**, from Unrestricted Web Access ("users can navigate to any webpage within the app or
freely browse the web"). Answering No would give 4+, but App Review checks this and rejects ratings
that look too low. Don't tick Made for Kids (only offered at 4+/9+, and permanent once approved) and
don't override the calculated rating.

Sources: [Age ratings reference](https://developer.apple.com/help/app-store-connect/reference/age-ratings),
[Set an app age rating](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating),
[New descriptors, Nov 2026](https://developer.apple.com/news/?id=yxkh08us).

---

## 5. Pricing and the Tip Jar

- **Price**: Free (Pricing and Availability), all territories.
- **In-App Purchases**: the four consumable tips in `docs/DEPLOYING.md` (Coffee, Sandwich, Lunch,
  Dinner). Each needs a display name, a description, a review screenshot of Settings → Support
  Satellite, and must be **added to the 1.0 version** before you submit, or review sees none of them.

Localisation for each tip (English U.K.; display name 35 max, description 55 max). All four are
**Consumable**, Family Sharing off.

| Product ID | Reference name | Price | Display name | Description |
|---|---|---|---|---|
| `com.warhound.satellite.tips.coffee` | Tip – Coffee | £2.99 | Coffee | A coffee for the developer. Thank you! |
| `com.warhound.satellite.tips.sandwich` | Tip – Sandwich | £4.99 | Sandwich | A sandwich to keep Satellite going. |
| `com.warhound.satellite.tips.lunch` | Tip – Lunch | £9.99 | Lunch | A proper lunch. Helps fund new features. |
| `com.warhound.satellite.tips.dinner` | Tip – Dinner | £99.99 | Dinner | A big thank-you that keeps Satellite free. |

**Review notes** (each tip's App Review section):
> An optional tip that supports the developer. It unlocks no content or features. Found in Settings → Support Satellite.

**Review screenshot** (each tip): a screenshot of Settings → Support Satellite showing the four tips.
Any iPhone screenshot size is accepted; the same image works for all four.

Tips don't load in TestFlight until the products exist (with this screenshot), the Paid Apps
Agreement is active and the build has the `tips.` IDs. So take the screenshot in the simulator, where
`Config/Satellite.storekit` supplies the four tips locally:

1. Open `Satellite.xcodeproj`. Product → Scheme → Edit Scheme → **Run** → **Options** →
   **StoreKit Configuration** → choose `Satellite.storekit` (in the Config folder). Close.
2. Pick an iPhone simulator, ⌘R. Add a starter feed if it asks, then gear → **Support Satellite**
   section, scrolled so all four tips and their prices show.
3. Simulator → **File → Save Screen** (⌘S). Upload that PNG as the review screenshot on each tip.

The StoreKit file only affects runs from Xcode. TestFlight and App Store builds ignore it and ask
Apple for the real products.

The Dinner tip at £99.99 is a very big jump from £9.99. Apple allows it, but tip jars usually top
out at £20–£50, and a £99.99 button can look like a mistake to reviewers and users. Worth considering
£24.99.

---

## 6. Screenshots

The app is iPhone only, so only iPhone screenshots are needed. Upload the largest size and App
Store Connect scales it for smaller phones:

| Display | Size (portrait) | Simulator |
|---|---|---|
| iPhone 6.9" | 1320 × 2868 | iPhone 17 Pro Max (or the newest Pro Max) |

How:
1. Xcode → scheme **Satellite** → the simulator above.
2. Product → Scheme → Edit Scheme → Run → Arguments → tick `-demo` (sample articles, so none of
   your own feeds appear). Useful extras: `-demoSheet articles`, `-demoSheet sources`, `-demoSheet settings`,
   `-demoEnd YES`, `-readerTypeface serif`, `-accentTheme violet`, `-appearance light`.
3. ⌘R, then in the simulator **File → Save Screen** (⌘S). Full-resolution PNGs land on the Desktop.
4. Five screens tell the story, in this order:
   1. The reader, dark (`-demo`): "One article, the whole screen"
   2. The reader in light with New York (`-appearance light -readerTypeface serif`)
   3. The one-line list (`-demoSheet articles`): "Everything new, at a glance"
   4. Sources grid (`-demoSheet sources`): "Follow any site in one tap"
   5. Settings with themes (`-demoSheet settings`): "Ten colours, matching icons"
5. **Untick `-demo` afterwards** so device builds use your real library.

The GitHub screenshot workflow uses a smaller phone and shrinks the images, so its output isn't
App Store size. Say if you want it to also save 1320 × 2868 copies.

---

## 7. Notes for App Review (App Review Information → Notes)

> Satellite is an on-device RSS, Atom and JSON Feed reader. There are no accounts, servers or
> tracking, and no sign-in is needed.
>
> To try it: on first launch choose an appearance, then tap "Browse Starter Feeds" and follow one
> or two feeds. Articles appear in the reader: swipe left for the next, right to go back. Tap the
> list button (top right) for a one-line list with search. "Import from Another App" (on the
> first screen, or in Sources) accepts OPML subscription files.
>
> Background fetch refreshes the user's feeds so new articles are ready when the app opens.
>
> NSAllowsArbitraryLoads is enabled because feeds, images and favicons come from thousands of
> independent websites, many still served over plain HTTP. Satellite only loads the sites the
> user chooses.
>
> All features are free. Settings → Support Satellite offers four optional consumable tips; they
> unlock nothing.

Contact details: [your name, phone, email]. Sign-in required: **No**.

---

## 8. Before pressing Submit for Review

- [ ] A 1.0 TestFlight build installed and used on a real iPhone
- [ ] Subtitle, promotional text, description, keywords, support URL filled in
- [ ] Privacy Policy URL points at the app branch and opens in a private browser window
- [ ] App Privacy → Data Not Collected, **published**
- [ ] Age rating questionnaire done
- [ ] Price: Free
- [ ] Four tip products created, each with a review screenshot, **attached to version 1.0**
- [ ] iPhone 6.9" screenshots uploaded (3 minimum, 5 suggested)
- [ ] Build selected under the version
- [ ] Review notes and contact details pasted
