# Ad Blocker for iPhone

Blocks ads and trackers in Safari. It has switches for ads, trackers and cookie
banners, a list of sites to leave alone, and a list of extra domains to block.
It collects nothing: Safari does the blocking, and the app never sees your browsing.

It works in Safari only. It can't block ads inside other apps, and ads that a site serves
from its own servers (such as YouTube's) will still get through.

## Install it on your iPhone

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
