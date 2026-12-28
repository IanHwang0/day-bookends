# Releasing for sale

`scripts/release.sh` makes a DMG that opens on a buyer's Mac without a warning: Developer ID signature, hardened runtime, Apple's notarization, stapled ticket. `scripts/bundle.sh` stays the everyday build for this Mac.

```sh
scripts/release.sh --check    # no Apple account needed; run it after changing the build
scripts/release.sh 1.0.0      # the real release, in dist/release/
```

It stops before building if the certificate or the notary profile is missing. A DMG keeps `-unnotarized` in its name until every check has passed, so sell only the one without it. Neither command touches `dist/JihuNotch.app`.

## Your checklist

### Apple (99 USD a year)
- [ ] 1. Join the [Apple Developer Program](https://developer.apple.com/programs/enroll/) with your legal name. One membership covers every app you sell, ani-plan included.
- [ ] 2. As the Account Holder, [create a "Developer ID Application" certificate](https://developer.apple.com/help/account/create-certificates/create-developer-id-certificates) and double-click it to install. Make the signing request on this Mac, or the private key will be missing. Back up the certificate with its key somewhere outside this repository.
- [ ] 3. Create an [app-specific password](https://support.apple.com/102654), then store it in the keychain. Run this yourself; it asks for the password, so it never lands in a file or in shell history:
  ```sh
  xcrun notarytool store-credentials jihunotch-notary --apple-id <Apple ID> --team-id <Team ID>
  ```
- [ ] 4. Run `scripts/release.sh 1.0.0`. The first submission can take much longer than the usual minutes. If it times out, the script prints the command that finishes the job.
- [ ] 5. Download the DMG in a browser on another Mac that has never run the app, and open it there. Apple calls this the best test; it also covers the microphone and shutdown permission windows under the hardened runtime.

### Paddle (5% + 50¢ a sale; for a price under $10, ask Paddle for a quote)
- [ ] 1. Open a [sandbox account](https://developer.paddle.com/build/set-up-checklist.md) and build the checkout there. It needs no verification.
- [ ] 2. Put up a website over HTTPS with what the app does, its price, terms (with your legal name), a refund policy and a privacy policy, all reachable from the menu. [Paddle checks for these](https://www.paddle.com/help/start/account-verification/what-is-domain-approval).
- [ ] 3. Open the live account, complete the verification, submit the domain, add payout details.
- [ ] 4. Create the product and a one-time price, and set the default payment link.
- [ ] 5. Buy it once in live with a 100% discount, and check that the download arrives.

### Decide before 1.0
- [ ] The final app name. Also the bundle identifier (`com.jihuian.jihunotch`): changing it after launch makes macOS treat the app as new, so buyers lose their settings and permissions.
- [ ] An app icon. There is none yet.
- [ ] How buyers unlock the app. It has no licence check, and Paddle Billing does not make licence keys: it sends a [webhook after payment](https://developer.paddle.com/get-started/how-paddle-works/digital-products.md), and something of ours has to send the key or the download.
- [ ] How buyers get updates. There is no updater.

## When it fails
- **Rejected by Apple:** the reasons are in `dist/release/notary-log.json`. Read it after a success too; it can hold warnings.
- **Several Developer ID identities:** set `SIGN_IDENTITY` to the one to use, as the message shows.
- **Another profile name:** set `NOTARY_PROFILE`.

Sources: Apple on [notarizing from the command line](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow), [signing](https://developer.apple.com/forums/thread/701514), [packaging](https://developer.apple.com/forums/thread/701581) and [testing](https://developer.apple.com/forums/thread/130560). Read on 2026-12-28.
