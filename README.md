# FajrRise · فجر

An alarm that gets you out of bed for Fajr. It rings through the phone's own alarm system and asks you to scan a QR code you placed away from your bed, then guides you to the prayer.

Free, no account, no ads, no analytics. English and Arabic. Prayer times default to the Jafari (Shia Ithna-Ashari) method.

> **Status: early version.** See [what has been tested](docs/TESTING.md). Until you have finished the checklist on your own phone, keep a second alarm set.

## How it works

1. Fajr times are downloaded about three months ahead, so the alarm also works offline.
2. The app plans the next 14 days: main, backup and rescue alarms, up to 30 at once.
3. It hands them to the phone, **asks the phone which alarms it holds**, and shows "Alarm is set" only for those.
4. Scanning your code cancels the rest of that morning's alarms. Dismissing an alarm does not.

"Dismissed", "scanned" and "prayed" are three separate records. The app never marks a prayer for you.

| | iPhone, iOS 26+ | iPhone, older iOS | Android 8+ |
|---|---|---|---|
| Alarm | AlarmKit | Notification, labelled as less reliable | `AlarmManager.setAlarmClock` |
| Rings with the app closed | Yes | Yes, but silent mode or Focus can mute it | Yes |
| Can be stopped without scanning | **Yes, iOS always allows it.** Backup and rescue still ring | Yes | Only with the emergency option, or by force-stopping the app |
| Growing volume | Built into the sound; iOS controls the volume | No | At 30 and 60 seconds |

## Technology

Flutter 3.50.4, Dart 3.14. Swift for iOS alarms and Kotlin for Android alarms. Data is saved on the phone. All dependencies are free: see the [budget audit](docs/BUDGET_AUDIT.md).

```
lib/domain     rules: alarm planning, QR, sleep, statistics (no Flutter)
lib/data       prayer-time download, saved data
lib/platform   connection to the native alarm code
lib/app        state, texts, theme
lib/features   screens
ios/Runner/Alarm                          Swift alarm code
android/app/src/main/kotlin/.../alarm     Kotlin alarm code
sounds/        original sounds, made by tool/make_sounds.mjs
```

## Install on Android

Each GitHub build of `main` produces an APK: open **Actions → Android build and tests**, choose a finished run and download **FajrRise-android** (needs a GitHub sign-in). These builds are signed with a debug key that can change between builds, so an update may need an uninstall first, which deletes the app's data.

To build it yourself with Flutter and the Android SDK installed:

```
flutter pub get
flutter run
```

## Install on an iPhone for $0

Windows cannot compile an iPhone app, and Apple's free signing lasts **7 days**. After that the app stops opening until it is renewed. Whether alarms that are already set still ring after that is unknown: assume they do not.

**With Windows, no Mac**

1. Install the latest iTunes from the Microsoft Store, then [AltServer](https://altstore.io) for Windows. Start AltServer with **Run as administrator**.
2. Connect the iPhone by cable and trust the computer. In iTunes, sign in and turn on **Wi-Fi sync** for the iPhone.
3. Click the AltServer icon in the taskbar and choose **Install AltStore**. It asks for an Apple Account. A separate free account used only for this limits the risk.
4. On the iPhone, trust your account under **Settings → General → VPN & Device Management**, and turn on **Settings → Privacy & Security → Developer Mode**.
5. On the iPhone, sign in to GitHub in Safari, open **Actions → iOS build**, choose a finished run and download any one file whose name starts with **FajrRise-unsigned**. Tap it in the Files app to get the `.ipa` file.
6. In AltStore, choose **My Apps → +** and select the `.ipa` file.
7. Renew it in AltStore at least once a week, with the PC running AltServer on the same Wi-Fi.

**With a borrowed Mac**

1. Install Xcode 26 and Flutter, then run `flutter pub get` in this folder.
2. Open `ios/Runner.xcworkspace`. Under **Signing & Capabilities**, choose your free Personal Team. If the bundle ID is taken, change it.
3. Connect the iPhone and press **Run**.

## First setup

- **Prayer times:** use your approximate location, a city, or a time you set yourself. A location is rounded to about 1 km, and the app explains this before sending it to [AlAdhan](https://aladhan.com/prayer-times-api). Compare the result with a timetable you trust, such as [Al-Maaref](https://almaaref.org.lb), and use **Adjust Fajr** for any difference.
- **QR code:** create it, print it or show it on another device, and put it near the bathroom or prayer area. Then use **Test my code**. Creating a new code makes the old one invalid.
- **Alarm check:** open **Settings → Alarm check**, fix anything marked red, and run the one-minute test with the phone locked.

- **Photo of an object (iPhone):** under **Wake-up challenge**, choose **Photo of an object** instead of the QR code. Take 4 photos of something fixed, such as the bathroom sink, and 3 from your bed, then test it. When the alarm rings, point the live camera at the object. Your QR code is offered as a backup after a minute.

## Permissions

| Permission | Why |
|---|---|
| Alarms (iOS), exact alarms (Android) | To ring at the right time |
| Notifications | Alarm screen on Android, bedtime reminders |
| Full-screen display (Android 14+) | To show the alarm over the lock screen |
| Camera | To scan the code or recognise your object. The object's photos are saved only on the phone; nothing is sent |
| Approximate location | Optional. Read once, when you ask |

## Known limits

- No alarm app can ring when the phone is off or its battery is empty.
- The alarm stops working if you remove its permission or force-stop it on Android. Some Android makers' battery savers block alarm apps.
- Open the app at least every two weeks. It reminds you before the planned alarms run out.
- Someone determined can scan a photo of their own code. The app cannot detect that.
- The object challenge is a comparison, not proof. It can miss your object, especially in poor light, and a photo of the object on another screen may fool it. Use the QR code if you want the strictest check. It is not available on Android yet.
- Time asleep is counted from "I'm going to bed" to the finished challenge. It is not measured.
- Not built yet: importing your own sound or Adhan, and a permanent weekly alarm for a manual Fajr time.

## Tests

```
flutter analyze
flutter test
```

`tool/emulator_test.sh` makes the real Android alarm ring on an emulator. GitHub runs all of these on every change. Details and phone checklists: [docs/TESTING.md](docs/TESTING.md).

## Publishing in stores

Not possible at $0. The App Store and TestFlight need a paid Apple membership, and Google Play needs a paid registration. If that changes, you would still need: your own signing key, a privacy policy page, screenshots, store descriptions, Google's declaration for exact alarms and full-screen alarms, and completed checklists on real phones.

## Privacy

Settings, history, your QR code and your object's photos stay on the phone. The photos are left out of iCloud and computer backups. The only outside service is AlAdhan, which receives your rounded location or city, the month and the calculation method. As with any website, it also sees your IP address.
