# $0 budget audit

Checked 22 December 2026. "Free" means no payment, trial or subscription.

## Verdict

- The app, its data and its alarms cost **$0**, with no backend, ads, accounts or analytics.
- Personal use on an iPhone 14 is possible for **$0**, but the app must be **renewed every 7 days**.
- Two things can **not** be had for $0: the Apple App Store / TestFlight (paid membership) and Google Play (paid registration). Neither is needed to use or share the app.

## Changed because of this audit

| Before | Now | Why |
|---|---|---|
| Paid Apple membership and TestFlight | Free Apple Account, 7-day signing | Costs money |
| `mobile_scanner` | Our own scanner: Apple AVFoundation on iOS, CameraX + ZXing on Android | On Android it uses Google ML Kit, whose SDK [collects device data and usage analytics](https://developers.google.com/ml-kit/android-data-disclosure) |
| `geolocator` | Our own one-time location request using the system API | On Android it uses Google Play services by default. We only need an approximate location |
| `qr_flutter` | `qr` with our own drawing | `qr_flutter` was last released in 2023 |

## App packages

| Package | Purpose | Licence | Cost |
|---|---|---|---|
| Flutter, Dart, material_ui | Framework and widgets | BSD-3 | Free, open source |
| http | Prayer-time download | BSD-3 | Free, open source |
| qr | QR generation on the device | BSD-3 | Free, open source |
| share_plus | Save or share the QR code and statistics | BSD-3 | Free, open source |
| shared_preferences | Settings and history on the phone | BSD-3 | Free, open source |
| ZXing core | Android QR reading on the device | Apache-2.0 | Free, open source |
| AndroidX CameraX, core, activity | Android camera and system helpers | Apache-2.0 | Free, open source |
| flutter_lints | Development only | BSD-3 | Free, open source |

The first plan also listed Riverpod, go_router, Drift, timezone, file_picker, path_provider and
flutter_local_notifications. They were dropped: Flutter itself and a little native code do the same work here.
Alarms, bedtime reminders, location and scanning are our own Swift and Kotlin.

## Platform features and services

| Item | Cost | Notes |
|---|---|---|
| Apple AlarmKit, AVFoundation | Free, not open source | Community reports say AlarmKit needs no entitlement and works with a free account. **To be proven on the iPhone 14** |
| Android AlarmManager | Free, open source | |
| AlAdhan API | Free, no key | Only needed to download times; the alarm works offline from saved times |
| Android SDK and emulator | Free | Google's licence must be accepted |
| Xcode | Free, not open source | macOS only |
| GitHub Actions macOS runner | Free for **public** repositories | Private repositories use a limited allowance, so we would not use one |
| AltStore Classic / AltServer | Free (AltStore is AGPL-3.0) | Installs apps from Windows with a free Apple Account |

## Getting the app onto an iPhone 14 for $0

Windows cannot compile an iOS app. macOS and Xcode are always needed for that step.

**Route A: no Mac of your own.** A public GitHub repository compiles the unsigned app on GitHub's free macOS runner. AltServer on Windows then signs and installs it with a free Apple Account.
Trade-offs: the source code is public, and AltServer needs your Apple Account sign-in. A separate Apple Account used only for this limits the risk.

**Route B: borrowed Mac.** Open the project in Xcode, choose your free "Personal Team", and run it on the iPhone by cable. Your sign-in goes only to Apple. You need the Mac again every 7 days.

### Limits of a free Apple Account

From [Apple](https://developer.apple.com/support/compare-memberships/): the app's signature expires after 7 days, up to 3 apps per device, up to 10 App IDs.

**After 7 days the app no longer opens** until it is renewed. AltStore can renew it when the iPhone and the PC running AltServer are on the same Wi-Fi, but this is not guaranteed.

**Reliability risk:** we do not know whether alarms already handed to iOS still ring after the signature expires. Until that is tested, assume they do not. The app will therefore:
- read its own expiry date, show it, and warn before it expires;
- never show an alarm later than the expiry date as safely scheduled.

Keep an alarm in the iPhone's Clock app as well until this has been proven.

## Sharing

| Audience | $0 route | Limits |
|---|---|---|
| Android users | APK file on GitHub Releases; F-Droid later | Google is rolling out developer verification, worldwide in 2027. Unregistered apps stay installable through an "advanced" flow; a limited account for hobbyists also exists. Check the rules before sharing |
| Android users, Google Play | None | Paid registration |
| iPhone users | Each person signs the app with their own free account | 7-day renewal for everyone |
| iPhone users, App Store | None | Paid membership |
