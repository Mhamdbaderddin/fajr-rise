# Testing

Each result has one of three levels. A pass at one level says nothing about the next.

| Level | What it covers |
|---|---|
| **Automated** | Rules, saved data, texts and screens, with a pretend phone |
| **Emulator** | The real Android alarm code on a virtual phone |
| **Real phone** | The only proof that the app wakes someone |

## Status

| Area | Automated | Emulator | Real phone |
|---|---|---|---|
| Prayer times, daylight saving, planning, no duplicates, QR rules, sleep, statistics, saved data | On every change | – | – |
| Screens in English and Arabic, light and dark | On every change | App start only | Not tested |
| Android alarm: closed, locked, Doze, restart, snooze, permission removed | – | On every change, Android 10, 12 and 15 | **Not tested** |
| Android camera scan, vibration, volume, clock and time-zone change | – | Not tested | **Not tested** |
| iPhone object matching | – | Apple's real comparison on sample pictures (on a Mac, not a phone) | **Not tested** |
| iPhone alarm, scan, sounds, 7-day expiry | – | Compiled only | **Not tested** |

The current results are in the repository's **Actions** tab.

## iPhone checklist (iOS 26+)

Do these during the day, with a second alarm set for the real Fajr. For each test: **Settings → Alarm check → Test in 1 minute**.

- [ ] Phone locked: it rings, and the alarm shows **Scan QR** and **Stop**.
- [ ] App swiped away in the app switcher: it still rings.
- [ ] Silent mode on: it still rings.
- [ ] A Focus such as Sleep on: it still rings.
- [ ] **Scan QR** opens FajrRise on the challenge (iOS may ask for an unlock first).
- [ ] The challenge keeps making sound until your code is scanned.
- [ ] Another QR code is refused.
- [ ] Each of the three sounds plays, and you would wake up to it.
- [ ] Alarm permission turned off in Settings: the home screen says **Alarm is NOT set**.
- [ ] Restart the phone after setting the test, without opening the app: it still rings.

Then with the real alarm. Use **Set Fajr time by hand** for a time soon from now:

- [ ] Press **Stop** without scanning: the backup rings, then the rescue.
- [ ] Scan after the first alarm: backup and rescue do **not** ring.
- [ ] The next Fajr time matches your trusted timetable.

Object challenge, if you use it:

- [ ] It recognises the object at Fajr, with only the light you normally use.
- [ ] It recognises it 10 times out of 10 from slightly different angles.
- [ ] From your bed, it never turns green, whatever you point it at.
- [ ] A similar object in another room is refused.
- [ ] After a minute without a match, **Use my QR code** appears and works.

Expiry, only while another alarm protects you:

- [ ] Note the expiry date in **Alarm check**. After it passes, does an alarm that was already set still ring? Write down the result, because nobody has confirmed this yet.

## Android checklist

The same tests, and also:

- [ ] The alarm screen appears over the lock screen without touching the phone.
- [ ] Sound grows after 30 and 60 seconds with **Progressive**, and vibration starts.
- [ ] Alarm volume at zero: the alarm is still audible, and your setting returns afterwards.
- [ ] Do Not Disturb on: it still rings.
- [ ] Battery saver on, and the phone unused overnight: it still rings.
- [ ] Restart, and do not unlock: it still rings.
- [ ] Change the time zone: the alarm rings at the correct moment.
- [ ] Notifications blocked: the home screen says **Alarm is NOT set**.
- [ ] Your phone maker's battery settings do not stop the app ([dontkillmyapp.com](https://dontkillmyapp.com)).
