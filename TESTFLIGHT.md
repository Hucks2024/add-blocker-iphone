# Put Feeds on your iPhone without a Mac

You need a paid Apple Developer account. GitHub builds and signs the app, then sends it to
Apple's TestFlight, which installs it. Only people you add to your Apple team can get it.

## 1. Register the app (developer.apple.com/account)

1. Open **Certificates, Identifiers & Profiles → Identifiers** and press **+**.
2. Choose **App IDs**, then **App**.
3. Description: `Feeds`. Bundle ID: **Explicit**, `io.github.hucks2024.feeds`. Register it.
4. On the account's **Membership details** page, note your **Team ID** (10 characters).

## 2. Create the app (appstoreconnect.apple.com)

1. Open **Apps**, press **+**, then **New App**.
2. Platform: iOS. Name: anything not already taken. Bundle ID: the one above. SKU: `feeds`.

## 3. Create a key (appstoreconnect.apple.com)

1. Open **Users and Access → Integrations → App Store Connect API → Team Keys**. Request access
   if asked.
2. Press **+**, name it `GitHub` and choose **Admin**. Apple's automatic signing needs that.
3. Note the **Issuer ID** and **Key ID**, and download the key. You can only download it once.

**This key gives control of your developer account.** Don't send it to anyone, paste it into a
chat or save it in the repository. If it ever leaks, revoke it on the same page.

## 4. Give GitHub the details

On github.com, open this repository's **Settings → Secrets and variables → Actions** and add four
repository secrets. GitHub hides them, even though this repository is public.

| Name | Value |
|---|---|
| `APPLE_TEAM_ID` | The Team ID from part 1 |
| `ASC_KEY_ID` | The Key ID from part 3 |
| `ASC_ISSUER_ID` | The Issuer ID from part 3 |
| `ASC_KEY_P8` | All the text in the downloaded key, including the BEGIN and END lines |

On an iPhone, rename the key file in Files to end in `.txt` so you can open it and copy the text.

## 5. Build and install

1. In this repository, open **Actions → Send Feeds to TestFlight → Run workflow**.
2. When it finishes, wait for Apple to process the build. It then appears under **TestFlight** in
   App Store Connect.
3. There, create an **Internal Testing** group and add yourself.
4. Install **TestFlight** from the App Store on your iPhone, sign in with the same Apple Account
   and install Feeds.

Each build works for 90 days. Run the workflow again for a fresh one.
