#!/usr/bin/env bash
# Checks on a running emulator that the real Android alarm rings.
# Usage: tool/emulator_test.sh app-debug.apk
# It sets a screen lock, so never run it on a phone you use.
set -u
APK=$1
APP=com.fajrrise.app
OUT=${OUT:-emulator-results}
mkdir -p "$OUT"
summary="" failed=0

[[ $(adb shell getprop ro.kernel.qemu; adb shell getprop ro.boot.qemu) == *1* ]] || {
  echo "This is not an emulator. Stopping."; exit 1; }
api=$(adb shell getprop ro.build.version.sdk | tr -d '\r')

dbg() { # action [extras...]
  local action=$1; shift
  adb shell am broadcast --include-stopped-packages -a "$action" \
    -n $APP/com.fajrrise.fajr_rise.alarm.DebugReceiver "$@" | tr -d '\r' |
    sed -n 's/.*data="\(.*\)".*/\1/p'
}
check() { # name, command that must succeed
  local name=$1; shift
  if "$@"; then summary+="PASS $name%0A"; echo "PASS $name"
  else
    summary+="FAIL $name%0A"; echo "FAIL $name"; failed=1; dbg state
    # Explains a missing alarm screen without needing the full log.
    summary+="     $(adb shell dumpsys window | tr -d '\r' | grep -m1 mCurrentFocus)%0A"
    summary+="     $(adb shell dumpsys activity activities | tr -d '\r' | grep -m1 -i ResumedActivity)%0A"
  fi
}
has() { [[ $(dbg state) == *"$1"* ]]; }
wait_for() { # seconds, text in the state
  local end=$((SECONDS + $1))
  while ((SECONDS < end)); do has "$2" && return 0; sleep 2; done
  return 1
}
dump_has() { # pattern, dumpsys arguments
  local pattern=$1; shift
  for _ in 1 2 3 4 5; do
    adb shell dumpsys "$@" | grep -qE "$pattern" && return 0
    sleep 2
  done
  return 1
}
sleep_phone() { adb shell input keyevent KEYCODE_SLEEP; sleep 2; }
stopped() { ! adb shell pidof $APP | grep -q '[0-9]'; }
# Older versions report this only through the start screen shown before unlock.
still_locked() {
  dump_has "RUNNING_LOCKED" activity users || dump_has "RUNNING_LOCKED" user ||
    dump_has "ResumedActivity.*FallbackHome" activity activities
}
late() { dbg state | sed -n "s/.*'lateMs':\(-\?[0-9]*\).*/\1/p"; }
shot() { adb exec-out screencap -p > "$OUT/$1.png"; }
wait_boot() {
  adb wait-for-device
  local end=$((SECONDS + 240))
  while ((SECONDS < end)); do
    [[ $(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r') == 1 ]] && return 0
    sleep 2
  done
  return 1
}

grant=(); ((api >= 23)) && grant=(-g)
adb install -r "${grant[@]}" "$APK" || exit 1

# 1. The app opens without crashing.
adb logcat -c
adb shell am start -W -n $APP/com.fajrrise.fajr_rise.MainActivity
sleep 20; shot app
check "app opens" dump_has "ResumedActivity.*MainActivity" activity activities
check "no crash" bash -c "! adb logcat -d | grep -q 'FATAL EXCEPTION'"

adb shell locksettings set-pin 1234
adb shell input keyevent KEYCODE_HOME

# 2. Locked phone, app process gone.
dbg clear
dbg schedule --ei seconds 35 --es kind 0001
dbg schedule --ei seconds 900 --es kind 0002
sleep_phone
adb shell am kill $APP; sleep 1
check "app process is gone" stopped
sleep 30
check "rings when locked and closed" wait_for 40 "'ringing':'0001'"
rang=$SECONDS
summary+="     fired $(late) ms after the planned time%0A"
check "ringing service in foreground" dump_has "isForeground=true" activity services $APP
check "alarm screen over the lock screen" dump_has "ResumedActivity.*AlarmActivity" activity activities
summary+="     screen seen $((SECONDS - rang)) s after ringing was noticed%0A"
check "screen turned on" dump_has "mWakefulness=Awake" power
check "sound playing as an alarm" dump_has "state:started.*USAGE_ALARM" audio
shot ringing
dbg scan --es text wrong
check "wrong code keeps ringing" has "'ringing':'0001'"
check "backup still set" has "'registered':'0002'"

# 3. Snooze, then the right code.
dbg snooze
check "snooze is registered" has "0004"
check "rings again after snooze" wait_for 100 "'ringing':'0004'"
dbg scan --es text fajrrise:v1:emulator-test
check "right code stops everything" has "'ringing':'none','registered':''"

# 4. Deep sleep (Doze).
dbg clear
sleep_phone
adb shell dumpsys battery unplug
adb shell dumpsys deviceidle force-idle
check "phone is in Doze" bash -c "adb shell dumpsys deviceidle get deep | grep -q IDLE"
dbg schedule --ei seconds 45 --es kind 0001
check "rings in Doze" wait_for 90 "'ringing':'0001'"
summary+="     fired $(late) ms after the planned time%0A"
adb shell dumpsys deviceidle unforce >/dev/null
adb shell dumpsys battery reset

# 5. Restart with the phone never unlocked afterwards.
dbg clear
dbg schedule --ei seconds 150 --es kind 0001
adb reboot; sleep 5
check "restarts" wait_boot
check "still locked after restart" still_locked
check "rings after restart before unlock" wait_for 240 "'ringing':'0001'"
check "sound after restart" dump_has "state:started.*USAGE_ALARM" audio
shot after-restart
dbg clear

# 6. Permission removed. Only Android 12 and 12L let the user do this.
if ((api == 31 || api == 32)); then
  dbg schedule --ei seconds 900 --es kind 0001
  adb shell appops set $APP SCHEDULE_EXACT_ALARM deny; sleep 3
  check "removed permission is noticed" has "'registered':'','exact':false"
  adb shell appops set $APP SCHEDULE_EXACT_ALARM allow
  check "alarm restored with the permission" wait_for 30 "'registered':'0001'"
fi
if ((api >= 33)); then
  adb shell pm revoke $APP android.permission.POST_NOTIFICATIONS; sleep 2
  check "blocked notifications are noticed" has "'notifications':false"
fi

adb logcat -d > "$OUT/logcat.txt"
level=notice; ((failed)) && level=error
echo "::$level title=Android API $api::$summary"
exit $failed
