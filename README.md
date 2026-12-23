# Ad Blocker for iPhone

Blocks ads and trackers in Safari. It has switches for ads, trackers and cookie
banners, a list of sites to leave alone, and a list of extra domains to block.
The app collects nothing: Safari does the blocking, and the app never sees your browsing.

The app works in Safari only. It can't block ads inside other apps, and ads that a site serves
from its own servers (such as YouTube's) will still get through.

## Block ads in all apps (no Mac needed)

`AdBlocker-AllApps.mobileconfig` is an iPhone settings profile that uses AdGuard's public DNS
service to block known ad and tracking servers in every app.

1. Save the file to the Files app on your iPhone and tap it.
2. Open Settings → General → VPN & Device Management, tap **Ad Blocker (all apps)** and
   install it. It says "Not Signed" because it's homemade.

It can't block ads that come from the same servers as the content, such as those in YouTube,
Instagram, Facebook and TikTok. Some apps may show an empty space where an ad was, and
rewarded ads in games may stop working. A VPN or iCloud Private Relay can bypass it.

AdGuard receives the names of the sites and servers your iPhone looks up, but not the pages
you view or what you type. To turn blocking off, remove the profile on the same settings screen.

## Install the Safari app

You need a Mac with [Xcode](https://apps.apple.com/app/xcode/id497799835), an iPhone
on iOS 16 or later, a cable and an Apple Account. The free account works, but the app
stops opening after 7 days until you press Run again. A paid Apple Developer account
extends that to a year.

1. Open `AdBlocker.xcodeproj` in Xcode.
2. Open `Config/Settings.xcconfig` and change `com.example.my-ad-blocker` to something
   unique, such as `com.yourname.adblocker`.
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

The built-in lists are in `ContentBlocker/filters.json`. They're a short, hand-picked set of
common ad and tracking companies, so they catch less than a full list such as EasyList.

After adding or removing source files, rebuild the project file with
`gem install xcodeproj && ruby scripts/generate_project.rb`.

## Tests

Run from this folder. The second step needs Linux with WebKitGTK
(`apt install gir1.2-webkit2-4.1 python3-gi xvfb`).

    mkdir -p .build
    swiftc -swift-version 5 Shared/*.swift Tests/main.swift -o .build/rule_tests
    .build/rule_tests ContentBlocker/filters.json .build
    xvfb-run -a python3 Tests/webkit_test.py .build
