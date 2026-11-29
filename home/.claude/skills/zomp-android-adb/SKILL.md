---
name: zomp-android-adb
description: Driving an Android phone over adb for device testing - wireless debugging and adb over TCP, keeping the screen usable, tapping through Settings with uiautomator (scripts/ui.sh), running tests on the device while it is on another network, pairing and unpairing Bluetooth devices without root, reading bond and link state, and capturing logcat. Load this before using adb to control a phone, pair or unpair a Bluetooth device on it, or read its logs during a hardware test.
---

# Android over adb

These extend `AGENTS.md`, which stays in force.

## Connecting

- **Always pass `-s <serial>`.** With wireless debugging the same phone is usually listed twice (`<ip>:<port>` and an mDNS `adb-<serial>._adb-tls-connect._tcp` entry), and a bare `adb` then fails with "more than one device".
- **Wireless debugging dies when the phone changes Wi-Fi network**, for example when a test makes it join a device's access point. The device shows `offline`; the user has to reconnect, and the port usually changes. Expect it, and read the result from the other end (the device's own log) instead of waiting on adb.
- **For tests that change networks, use adb over TCP**: with the device connected, `adb tcpip 5555`, then `adb connect <ip>:5555`. It comes back with a plain `adb connect` once the device is on its usual network again; only a reboot turns it off. Some devices already listen on 5555 (`adb mdns services` shows `_adb._tcp`).
- **In Git Bash, `export MSYS_NO_PATHCONV=1`** before any command with a device path. Otherwise `/sdcard/ui.xml` becomes `C:/Program Files/Git/sdcard/ui.xml` on the phone side.

## Tests that take the device off its network

adb can't follow the device onto another network, so run the test as a script on the device and read its log afterwards:

- Push it to `/data/local/tmp`, and start it detached so it outlives the adb session: `adb shell 'cd /data/local/tmp && setsid nohup sh test.sh > test.log 2>&1 < /dev/null &'`.
- Join a network with `cmd wifi connect-network <ssid> wpa2 <passphrase>`; wait for an address with `ip -4 addr show wlan0`. End with `cmd wifi forget-network <id>` (from `cmd wifi list-networks`), and the device returns to its usual network by itself.
- **Android leaves a network without internet** as soon as its access point disappears, and doesn't go back to it by itself. A test of reconnection has to ask again, as an app such as Android Auto would.
- **The device shell's arithmetic is 32-bit.** Uptime in milliseconds passes 2^31 after 25 days, after which comparisons go wrong silently. Measure time from the script's start: `s0=$(cut -d' ' -f1 /proc/uptime)`, then `awk -v s0="$s0" '{printf "%d", ($1 - s0) * 1000}' /proc/uptime`.

## Keeping the screen usable

- Taps cannot get past a PIN lock screen. Check with `adb shell dumpsys window | grep isKeyguardShowing`. If it is `true`, try `input keyevent KEYCODE_WAKEUP` then `wm dismiss-keyguard`, which clears a lock without a PIN; if it is still `true`, ask the user to unlock.
- `adb shell svc power stayon true` keeps the screen on only while the phone is charging (`dumpsys battery`). Otherwise raise `settings put system screen_off_timeout <ms>`.
- **Record every setting you change and put it back** when the test is done (`settings get` first). Tell the user what you changed if you leave it changed.

## Tapping through the UI

1. `adb shell uiautomator dump /sdcard/ui.xml` and `adb pull` it. Each `<node>` has `text`, `content-desc`, `resource-id` and `bounds="[x0,y0][x1,y1]"`; tap the centre with `adb shell input tap X Y`.
1. Dump again after every tap. Screens and dialogs change, and stale coordinates tap the wrong thing.
1. Scroll with `input swipe`; a long list needs a find-or-scroll loop. Dialog buttons have ids `button1` (confirm) and `button2` (cancel).

`scripts/ui.sh` beside this file (POSIX `sh`, so Git Bash, Linux and macOS) does all three: `list` prints every element with its centre, `tap "<text>"` taps the element whose text or description matches exactly, and `wait "<text>" [seconds]` waits for one to appear, such as a device in a Bluetooth scan. Set `ADB_SERIAL` first. Each call dumps the screen afresh.

## Bluetooth

- Open settings with `adb shell am start -a android.settings.BLUETOOTH_SETTINGS`. On Samsung the screen lists paired devices, then **Available devices**; tap **Scan** to rescan, or a new device never appears.
- On stock Android, **Pair new device** starts the scan; a device can take 10-20 s to appear.
- **Pair:** tap the device's title under Available devices, then **Pair** in the dialog. A Just Works device asks "Pair with `<name>`?" with an option to share contacts and call history; leave it off for a test device.
- **Unpair:** on Samsung, tap the gear (`content-desc` `<name>, Device settings`), then **Unpair**, then **Unpair** again in the confirmation dialog. On stock Android, tap `<name>. Configure device detail.`, then **Forget**, then **Forget device**.
- **There is no shell command to remove one bond without root.** `cmd bluetooth_manager factoryReset` exists and wipes every bond on the phone; never use it.
- When the peer device has lost its link key (reflashed, reset), the phone's old bond fails with an authentication or connection error. Unpair and pair again.
- Two devices can show the same name (one address, old and new firmware). Unpair by checking the address in `dumpsys bluetooth_manager`.

## Reading state

- `adb shell dumpsys bluetooth_manager` lists each known device with `ACL BR/EDR:Y|N` and its encryption status: the quickest check that a link is up. It also keeps devices that are no longer bonded. To confirm a bond change, read its `Bonded devices:` section, which lists only current bonds, or logcat: `removeBond`, `BOND_BONDED => BOND_NONE`.
- Link drops show in logcat as `btif_dm_acl_evt ... ACL link down ... reason:HCI_ERR_<reason>`; the reason is the HCI error code the controller gave.
- `adb logcat -c` before a test, then `adb logcat -v time > file` in the background, so the capture holds only the test. Apps log their own milestones under their tags (Android Auto logs connection steps under `GH.ConnLoggerV2`).
