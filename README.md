# Ad Blocker for iPhone

Blocks ads and trackers in Safari. It has switches for ads, trackers and cookie
banners, a list of sites to leave alone, and a list of extra domains to block.
The app collects nothing: Safari does the blocking, and the app never sees your browsing.

The app works in Safari only. It can't block ads inside other apps, and ads that a site serves
from its own servers (such as YouTube's) will still get through.

## Block ads in all apps (no Mac needed)

These iPhone settings profiles block known ad and tracking servers in every app, on both
Wi-Fi and mobile data. Install **one**:

| File | Service | Ad and tracker addresses blocked* |
|---|---|---|
| `AdBlocker-Strong.mobileconfig` | Control D with the HaGeZi Pro++ list | 68 of 70 |
| `AdBlocker-AllApps.mobileconfig` | AdGuard | 57 of 70 |

*Tested against the live services on 23 December 2026 with a hand-picked set. Neither blocked
any of 62 everyday addresses, such as banks, shops and messaging. The strong one is still more
likely to break something, so switch to the AdGuard one if an app stops working.

1. Save the file to the Files app on your iPhone and tap it.
2. Within 8 minutes, open Settings → General → VPN & Device Management, tap the downloaded
   profile and install it. It says "Not Signed" because it's homemade.
3. On iOS 27, also turn off Settings → Wi-Fi → Connectivity Assist, which may let ads through.

**To pause it**, go to Settings → General → VPN & Device Management → DNS and choose
Automatic. Do this if a hotel or café Wi-Fi sign-in page won't open. **To remove it**, delete
the profile on the same screen.

**What it can't do**
- Block ads that come from the same servers as the content, such as those in YouTube,
  Instagram, Facebook and TikTok.
- Work alongside most VPNs, which replace it. iCloud Private Relay may bypass it.
- Open sponsored links. The "Sponsored" results at the top of Google may not load when
  tapped. Ordinary results aren't affected.

The service you choose receives the names of the sites and servers your iPhone looks up, but
not the pages you view or what you type.

## Blur ads on Facebook, Instagram and LinkedIn (no Mac needed)

`BlurAds.user.js` blurs sponsored posts on these websites in Safari. Tap one to show it. It
can't change the Facebook, Instagram or LinkedIn **apps**, because iPhones keep apps separate.

1. Install the free **Userscripts** app from the App Store, open it and choose a folder.
2. In the Files app, save `BlurAds.user.js` into that folder.
3. In Settings → Apps → Safari → Extensions, turn on Userscripts and allow it on
   facebook.com, instagram.com and linkedin.com.
4. Open those sites in Safari instead of their apps. If a link opens the app, press and hold
   it and choose Open in Safari.

When a page opens, a blue "Blur Ads is on" message shows for a few seconds. If you don't see it,
the script isn't running: check you're in Safari and not the app, then check step 3.

It has only been tested on made-up pages, not the real sites. It looks for labels such as
"Sponsored" and "Promoted", so it may miss some ads, and a site redesign can stop it working.

## Feeds: Instagram and LinkedIn in one app

The `Feeds` app shows Instagram's and LinkedIn's websites in one app, with adverts removed. You
sign in on their own pages inside it, and it doesn't read, save or send your password.

With a paid Apple Developer account, you can install it without a Mac: see
[TESTFLIGHT.md](TESTFLIGHT.md). With a Mac, follow the steps below, but choose your team for the
**Feeds** target, choose **Feeds** at the top of the window before you press Run, and skip step 6.

- LinkedIn's feed is kept to people and pages you follow, and posts your connections reacted to.
  You can turn that off in the app's settings.
- These are the websites, so there are no notifications and some app features are missing.
- "Continue with Google" may refuse to work inside it. Use your email and password.
- Adverts in stories and reels are blurred, not removed. Some adverts may be missed.
- It's a personal project, not made or approved by Instagram or LinkedIn.

## Install the Safari app

You need a Mac with [Xcode](https://apps.apple.com/app/xcode/id497799835), an iPhone
on iOS 16 or later, a cable and an Apple Account. The free account works, but the app
stops opening after 7 days until you press Run again. A paid Apple Developer account
extends that to a year.

1. Open `AdBlocker.xcodeproj` in Xcode.
2. Open `Config/Settings.xcconfig` and change both IDs to something unique,
   such as `com.yourname.adblocker`, if you copied this project.
3. In Xcode's settings, open the Accounts tab and add your Apple Account.
4. Click the blue AdBlocker project, then **Signing & Capabilities**. Choose your team for
   **both** targets: AdBlocker and ContentBlocker.
5. Connect your iPhone, choose it at the top of the window and press **Run** (▶).
   - If asked, turn on Settings → Privacy & Security → Developer Mode on the iPhone.
   - If the iPhone says the developer isn't trusted, go to Settings → General →
     VPN & Device Management and trust your account.
6. On the iPhone, go to Settings → Apps → Safari → Extensions and turn on Ad Blocker.
   On iOS 17 or earlier, Safari is in the main Settings list.

If a site doesn't work properly, add it to **Allowed sites** in the app and reload the page.

## Change what is blocked

- `ContentBlocker/filters.json` is a short hand-picked list that you can edit.
- `ContentBlocker/easylist.json` has about 29,000 domains and 13,000 ad-box patterns from
  EasyList and EasyPrivacy. To update it, follow the steps at the top of
  `scripts/update_lists.py`. Its licence is in `LICENSE-EasyList.md`.

After adding or removing source files, rebuild the project file with
`gem install xcodeproj && ruby scripts/generate_project.rb`.

## Tests

GitHub runs these on every push. To run them yourself from this folder (the last step needs
Linux with `apt install gir1.2-webkit2-4.1 python3-gi xvfb`):

    mkdir -p .build
    swiftc -O -swift-version 5 Shared/*.swift Tests/main.swift -o .build/rule_tests
    .build/rule_tests ContentBlocker .build
    xvfb-run -a python3 Tests/webkit_test.py .build

`node Tests/blur_test.js` tests the blur script. It needs Playwright and isn't run by GitHub.
