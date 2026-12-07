# Deploying Satellite

Three ways onto a phone: straight from Xcode (free or paid Apple account), **Xcode Cloud**
(paid Developer Program, built & signed by Apple straight to TestFlight — no API keys or GitHub
secrets to manage), or **GitHub Actions** (one click once secrets are set).

## On your iPhone from Xcode

The same as Orbit (Orbit's docs/DEPLOYING.md has the full walkthrough and troubleshooting):

1. GitHub Desktop → clone `tom-landy/Satellite`, branch `review/hardening-fixes`.
2. Open `Satellite.xcodeproj`, select the **Satellite** target → Signing & Capabilities → Team.
   The project already carries Orbit's team (`NL3QDK93K4`); pick it if Xcode asks.
3. Plug the phone in, choose it as the run destination, ⌘R.

The bundle ID is `com.warhound.satellite` (`SATELLITE_BUNDLE_ID` in the project's build settings).
Change it before the first TestFlight upload if you want something else; it's fixed after that.

## TestFlight via Xcode Cloud (recommended)

The repo is already Xcode Cloud ready: shared `Satellite` scheme, automatic signing (`NL3QDK93K4`),
zero third-party packages, `ITSAppUsesNonExemptEncryption = false`, privacy manifest, and
`ci_scripts/ci_post_clone.sh` (which runs FeedKit's offline tests before every archive).

### Once, in App Store Connect (no Mac needed) or Xcode

1. **Create the app record** (skip if already created): **App Store Connect → Apps → + → New App**:
   iOS · Name **Satellite** (or **Satellite Reader** if taken) · English (UK) · Bundle ID
   `com.warhound.satellite` (register it first at developer.apple.com → Identifiers → App IDs if
   missing, no extra capabilities needed) · SKU `satellite-ios`.
2. **Connect Xcode Cloud**:
   - In a browser: **App Store Connect → Satellite → Xcode Cloud → Get Started**, or
   - In Xcode: open `Satellite.xcodeproj`, **Integrate → Create Workflow…**.
   Grant the Xcode Cloud GitHub app access to `tom-landy/Satellite` when prompted.
3. **Configure the workflow**:
   - **General**: Project `Satellite.xcodeproj` · Scheme **Satellite**.
   - **Environment**: **Latest Release (Xcode 26 or later)** and latest macOS.
   - **Start Conditions**: trigger on push to your release branch (`review/hardening-fixes`,
     or `main` if renamed), **or** leave automatic triggers off and click **Start Build** manually
     while multiple agents are pushing.
   - **Actions**: **Archive – iOS** · Scheme **Satellite** · Deployment Preparation:
     **TestFlight (Internal Testing Only)** (switch to **TestFlight and App Store** when ready to
     submit publicly).
   - **Post-Actions**: add **TestFlight Internal Testing** and select your internal tester group so
     builds appear automatically in the TestFlight app on your iPhone.
4. Click **Save**, then **Start Build** to run your first archive.

### Notes for Xcode Cloud

- **Build numbers (important if you previously uploaded via GitHub Actions):** Xcode Cloud
  auto-increments integer build numbers (`1`, `2`, `3`…). If an earlier GitHub Actions build used a
  dotted build number (e.g. `1.7`) on the same `MARKETING_VERSION`, either run
  `tools/bump-version.sh` (`0.1 → 0.2`) or set **Next Build Number** under **App Store Connect →
  Satellite → Xcode Cloud → Settings → Build Number** to a higher integer (e.g. `10`).
- **Tests:** `ci_scripts/ci_post_clone.sh` runs automatically right after clone and fails the build
  early if any offline `FeedKit` test fails.
- **Release notes (optional):** adding `TestFlight/WhatToTest.en-GB.txt` in the repo root lets
  Xcode Cloud attach "What to Test" notes automatically.

## TestFlight via GitHub Actions

### Once, in a browser

1. **App Store Connect → Apps → + → New App**: iOS · Name **Satellite** (or **Satellite Reader**
   if taken) · English (UK) · Bundle ID `com.warhound.satellite` (if it isn't in the list, register
   it at developer.apple.com → Identifiers → App IDs, with no extra capabilities) · SKU `satellite-ios`.
2. **API key**: App Store Connect → Users and Access → Integrations → App Store Connect API → **+**.
   Name “GitHub”, access **Admin** (needed for Xcode's cloud signing to create the distribution
   certificate; App Manager isn't enough). Download the `.p8` (you only get one chance), and note
   the **Key ID** and the **Issuer ID** at the top of the page. If Orbit already has one, reuse it.
3. **GitHub secrets**: github.com/tom-landy/Satellite → Settings → Secrets and variables →
   Actions → New repository secret, four times:
   - `ASC_KEY_ID`: the Key ID
   - `ASC_ISSUER_ID`: the Issuer ID
   - `ASC_KEY_P8`: open the `.p8` in TextEdit and paste the whole text, including the BEGIN/END lines
   - `TEAM_ID`: optional; leave it out to use the team in the project

### Each release

1. Run `tools/bump-version.sh` and commit (0.1 → 0.2). Optional for test builds: every upload
   gets its own build number anyway (version 0.1, run 7 → build 1.7).
2. GitHub → **Actions → TestFlight → Run workflow** (on the branch you want to ship).
3. About 15 minutes for the build, then 10–30 for Apple to process it. It appears under
   App Store Connect → Satellite → TestFlight. The first time, add yourself under
   **Internal Testing → +**.
4. Install the **TestFlight** app on the phone, accept the invite, tap **Install**.

## Submitting 1.0 to the App Store

Satellite 1.0 is configured as **iPhone-only** (`TARGETED_DEVICE_FAMILY = 1`), free with an
optional StoreKit 2 Tip Jar and zero data collection.

### 1. Create the 4 Tip Jar In-App Purchases (App Store Connect → Satellite → In-App Purchases)

Create four **Consumable** products with these exact Product IDs (`tips`, plural: the earlier
`com.warhound.satellite.tip.*` IDs are burned, since Apple never lets a product ID be reused, even after deleting it) (and attach all four to the 1.0
App Store version submission):

| Product ID | Reference Name | Price (UK) |
|---|---|---|
| `com.warhound.satellite.tips.coffee` | Coffee | £2.99 |
| `com.warhound.satellite.tips.sandwich` | Sandwich | £4.99 |
| `com.warhound.satellite.tips.lunch` | Lunch | £10.99 |
| `com.warhound.satellite.tips.dinner` | Dinner | £99.99 |

For each product, add an English localization (e.g. Display Name **Coffee**, Description
*Optional tip to support Satellite's development*) and attach a screenshot of Settings → Support
Satellite for App Review.

### 2. App Store Connect metadata

- **Xcode Cloud Archive action:** under **Manage Workflows → Default → Archive – iOS**, set
  **Deployment Preparation** to **TestFlight and App Store**.
- **Privacy Policy URL:** `https://github.com/tom-landy/Satellite/blob/review/hardening-fixes/PRIVACY.md`
  (or any hosted copy of `PRIVACY.md`).
- **App Privacy:** answer **Data Not Collected** (matches `Satellite/PrivacyInfo.xcprivacy`).
- **App Review Notes** (copy-paste):
  > Satellite is a standalone on-device RSS/Atom/JSON Feed reader with no accounts, servers, or
  > tracking. Tap "Browse Starter Feeds" on the welcome screen to subscribe to sample feeds in
  > one tap. `NSAllowsArbitraryLoads` is enabled because arbitrary third-party RSS feeds and site
  > favicons across the open web still use HTTP. All features are free; the Tip Jar in Settings
  > contains optional consumable tips only.

### If a build fails

| Message | Fix |
|---|---|
| *Missing repo secrets* | Step 3 in GitHub Actions setup above. |
| *No profiles for 'com.warhound.satellite' were found* / *Cloud signing permission error* | GitHub Actions: API key needs **Admin** access. Xcode Cloud: verify automatic signing and bundle ID match App Store Connect. |
| *No suitable application records were found* | The app record doesn't exist yet, or its bundle ID differs (`com.warhound.satellite`). |
| *The bundle version must be higher than the previously uploaded version* | Run `tools/bump-version.sh`, commit, or raise **Next Build Number** in Xcode Cloud → Settings. |
| *SDK version issue … must be built with the iOS 26 SDK* (or 27 from April 2027) | Pick **Latest Release (Xcode 26+)** in Xcode Cloud Environment (or update `runs-on` in GitHub Actions). |
| Anything else | Copy the red lines from the failed step to me. |

Privacy: the app ships a privacy manifest (`Satellite/PrivacyInfo.xcprivacy`) declaring no
tracking and no data collected, plus a plain-English policy in `PRIVACY.md`.
