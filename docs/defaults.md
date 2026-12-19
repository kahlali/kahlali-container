# Default settings

[繁體中文](defaults.zh-TW.md)

This page lists the supervision and lock settings of this image that you can change, with their defaults. Supervision is how Kahlali watches your managed app, the app you hand to Kahlali, and restarts it when something goes wrong. To change a setting you need an `admin` account. Every change is written to the activity log.

- You change **supervision** settings over the local REST API. The console has no page for them.
- You change the **restriction set** and lock mode in the console, under **Apps › Lock & on-site access**.

## Supervision

```http
PUT /api/v1/managed/supervisor
Authorization: Bearer <token of an admin account>
Content-Type: application/json

{"set": {"cooldown_after": 5, "cooldown_ms": 600000}}
```

- Kahlali checks all values in a request first. If one key is unknown or one value is out of range, nothing is written, and the answer is `400`.
- To put a setting back to its default, send `null` as its value.
- `POST /api/v1/managed/supervisor/reset` clears the counts only: crashes in a row, the time window, and a cool-down or give-up in progress. With `{"reboots": true}` it also clears today's restart count. It does not change any setting. To put a setting back to its default, send `null` for it.
- `GET /api/v1/managed/supervisor` returns every setting with its current value, its default and its range. That includes some settings that are not listed here. Those may change or go away between releases.
- This is a console endpoint, not part of the stable API for apps. How to sign in is in [REST usage](https://github.com/kahlali/kahlali-sdk/blob/main/docs/en/04-rest.md#sign-in).

In the tables, `1` means on and `0` means off. `_ms` means milliseconds and `_s` means seconds.

### Restart, back-off and cool-down

Back-off means that after each crash in a row, Kahlali waits longer before it restarts the app. Cool-down means that after too many crashes in a row, Kahlali pauses for a while before it tries again.

| Setting | REST key | Default | Range |
|---|---|---|---|
| Supervision on or off (off: the app is neither started nor brought back; a running app is not stopped) | `enabled` | `1` | `0`, `1` |
| Wait before the first restart after a crash | `backoff_initial_ms` | `1500` (1.5 s) | `500`–`60000` |
| Each further crash in a row multiplies the wait by | `backoff_factor` | `2.0` | `1.0`–`10.0` |
| Longest wait | `backoff_max_ms` | `300000` (5 min) | `1000`–`3600000` |
| The count of crashes in a row goes back to zero when the app has run for | `stable_reset_ms` | `60000` (1 min) | `5000`–`3600000` |
| Cool-down starts at this many crashes in a row | `cooldown_after` | `10` | `1`–`1000` |
| Length of the cool-down | `cooldown_ms` | `1800000` (30 min) | `60000`–`86400000` |
| Try again after the cool-down (off: give up until you reset or resume it, end maintenance, switch to lock mode, turn supervision back on, or the device restarts) | `cooldown_retry` | `1` | `0`, `1` |
| An app update does not count as a crash | `exclude_update` | `1` | `0`, `1` |
| A deliberate stop stays in force after a restart | `stop_persist` | `1` | `0`, `1` |
| Open the app's screen again when it still runs but has closed all its screens, after | `fg_no_activity_relaunch_s` | `15` (`0` = never) | `0`–`3600` |
| Bring the app back to the front when another app has covered it in lock mode, after | `fg_covered_return_s` | `300` (5 min; `0` = never) | `0`–`86400` |

A crash while Kahlali is waiting to restart the app also counts. For example, Android itself may open the app again, and it crashes again. Crashes during a cool-down do not count.

In lock mode, Kahlali also force-stops the app when the cool-down starts, or when Kahlali gives up (`cooldown_retry` off). Otherwise Android would open the app again by itself during the cool-down (see the next paragraph). Until the cool-down ends, the device screen shows "Restarted repeatedly, paused for N s". The app's row in **Apps › Managed app** in the console shows the same. This stop does not count as a crash. In unlocked mode, the app is not stopped.

The wait applies only when Kahlali starts the app. Sometimes Android starts it first. When the app crashes on a screen other than its first one, Android itself reopens the app right away at the screen below, without waiting. This is standard Android behaviour, also in lock mode. The crash still counts towards the cool-down. The same happens when someone leaves the read-only console with Back while Kahlali is waiting: Android opens the app again before the wait is over. The read-only console is the Kahlali console shown on the device screen while it is locked. Once the cool-down starts, none of this happens any more (see above).

### Restarting Android when restarts of the app do not help

In locked mode, Kahlali restarts Android when the app keeps crashing. In unlocked mode it does not, unless `unlocked_supervise` is `full`. In a container, restarting Android stops the container, and Docker's restart policy starts it again. So keep `--restart unless-stopped`.

| Setting | REST key | Default | Range |
|---|---|---|---|
| Allow it | `escalate` | `1` | `0`, `1` |
| After this many crashes within the time window | `escalate_after` | `20` | `2`–`10000` |
| Time window | `window_ms` | `7200000` (2 h) | `60000`–`604800000` |
| At most this many times a day | `reboot_daily_max` | `2` | `0`–`24` |
| Crashes this soon after a start do not count towards it | `boot_grace_ms` | `300000` (5 min) | `0`–`3600000` |

### ANR and crash dialogs

| Setting | REST key | Default | Choices or range |
|---|---|---|---|
| Crash and ANR dialogs: `hide` = never shown, an app that hangs in the foreground is ended and brought back; `auto` = hidden only when the local screen is turned off; `show` = shown, from the first crash on. Android shows these dialogs only when the device has a touchscreen, a keyboard or other input attached; a container you only see through scrcpy has none, so no dialog appears there | `error_dialogs` | `hide` | `hide`, `auto`, `show` |
| When a dialog is shown and the managed app stays in it, end the app after | `error_kill_ms` | `30000` (30 s; `0` = never) | `0`–`600000` |

### Unlocked mode, app installs and logs

| Setting | REST key | Default | Choices or range |
|---|---|---|---|
| Supervision while unlocked: `crash_only` = open the app once at each start, bring it back after a crash or ANR only; `off` = do nothing; `full` = open it at each start and bring it back whenever it ends, as when locked (back-off, cool-down, and *Force stop* in Android settings has no effect on it), but it is not kept in the foreground: someone can leave it with Home | `unlocked_supervise` | `crash_only` | `crash_only`, `off`, `full` |
| Lock mode when nobody has switched it yet: `auto` = unlocked in this edition | `lock_mode_default` | `auto` | `auto`, `locked`, `unlocked` |
| Largest APK that can be uploaded, in MB | `apk_max_mb` | `300` | `1`–`2048` |
| Record every app the system ends (**Tools › App kill log**) | `killlog` | `1` | `0`, `1` |
| Size limit of that record, in KB | `killlog_kb` | `1024` | `64`–`16384` |

**After the setup wizard.** The `auto` above is where the device starts. In this edition, finishing the setup wizard then locks the device once, with the full-screen web page as the managed app. The page is the built-in demo page until you set an address under **Apps › Managed app**, on the **Web page (full screen)** card. This happens once for each data volume, and once more when you finish the wizard after **Reset Kahlali settings**. That reset also puts the page back to the built-in demo page and turns the test button back on. Otherwise your own changes stay. The self-heal test button is also on from the start in this edition and does not turn off by itself. An admin can turn it off with the **Test button** switch on the **Self-heal test** card on the same page, and it then stays off after the device restarts. Neither of these is a REST setting in the table. See [What you see when the device is locked](../README.md#what-you-see-when-the-device-is-locked).

### Android confirmations, maintenance and the lock hint

Nobody sits at the container's screen to answer the questions Android asks the user. So Kahlali answers them by these rules.

Two terms appear in this table. **Maintenance mode** is a temporary state for a technician on site. The device leaves the lock, and the managed app stops until maintenance ends. **Local accounts** are the console's own accounts, stored on the device, such as `admin` and `engineer`. An admin creates them in the console. `admin` can do everything, including unlocking. `engineer` is for maintenance and diagnostics. The roles are listed in [Accounts and roles](https://github.com/kahlali/kahlali-sdk/blob/main/docs/en/04-rest.md#accounts-and-roles).

| Setting | REST key | Default | Choices or range |
|---|---|---|---|
| USB device access (and which app opens a device when it is plugged in): `managed` = only the managed app, granted when the device is plugged in; `all` = any app that asks; `none` = always refused | `prompt_usb` | `managed` | `managed`, `all`, `none` |
| An app asks to set up a VPN: `managed` = the managed app and the apps in `prompt_vpn_allow`; `list` = only those apps; `none` = always refused | `prompt_vpn` | `managed` | `managed`, `list`, `none` |
| A computer whose adb key was not passed at start asks for USB debugging: `auto` = refused in the container (add computers with the adb keys you pass at start, see [adb keys](running.md#adb-keys)); `deny` = refused; `allow` = allowed and remembered; `allow_once` = allowed this time; `system` = the Android dialog decides | `prompt_adb` | `auto` | `auto`, `deny`, `allow`, `allow_once`, `system` |
| Maintenance mode ends by itself and the device locks again after this many minutes without input on the device screen and without changes from the console (`0` = never) | `maint_idle_min` | `30` | `0`–`1440` |
| Before it ends, the device screen counts down this many seconds; any input keeps maintenance going | `maint_idle_grace_sec` | `60` | `10`–`600` |
| How many times the device screen shows how to leave lock mode when it locks (`0` = never) | `lock_hint_times` | `1` (release images: `0`; ticking *Show the tip on the device (how to leave lock mode)* when you lock shows it anyway) | `0`–`10` |
| Maintenance escape: tapping a corner of the device screen opens a sign-in screen on the device; a local account that is accepted there enters maintenance mode | `escape_enabled` | `1` | `0`, `1` |
| Which corner (in the current screen orientation) | `escape_corner` | `top_right` | `top_right`, `top_left`, `bottom_right`, `bottom_left` |
| Size of the corner area, in dp (a square) | `escape_zone_dp` | `48` | `32`–`160` |
| How many taps open the sign-in screen | `escape_taps` | `5` | `3`–`10` |
| All taps must fall within this time, counted from the first; a tap outside the corner starts over | `escape_window_ms` | `3000` (3 s) | `1000`–`10000` |
| Also listen for the USB keyboard key combination set in `escape_key` (below) to open the same sign-in screen; not registered while `escape_enabled` is `0`. Not yet verified with a physical keyboard | `escape_key_enabled` | `1` | `0`, `1` |
| Who may enter maintenance from that screen: `admin` = only `admin`; `engineer` = `admin` and `engineer` | `escape_roles` | `engineer` | `admin`, `engineer` |
| Wrong passwords in a row on that screen before it locks: 30 s, doubling with each further wrong password, up to 15 minutes; one success clears the count | `escape_fail_free` | `3` | `1`–`20` |

**Maintenance escape.** The maintenance escape is how a technician gets into maintenance mode on the device itself. It is on in this image. On a locked device, tap the top-right corner of the device screen 5 times within 3 seconds. In the container, the device screen is the one you see in scrcpy. Then sign in with a local `admin` or `engineer` account. The setting `escape_key` names a USB keyboard key combination meant to open the same sign-in screen. It has not yet been verified with a physical keyboard. Its default is `ctrl+alt+shift+m`. The format is `ctrl`, `alt`, `shift` or `meta` plus a letter, a digit or `f1`–`f12`, with at least one of `ctrl`, `alt` or `meta`. The corner taps and the sign-in have been checked in the container. The console of this edition has no card for these settings yet. Change them over REST, as shown under [Supervision](#supervision). To turn the escape off: `{"set": {"escape_enabled": 0}}`.

## Restriction set

The restriction set is a group of device restrictions, applied through standard Android Device Owner policies. You find it in the console under **Apps › Lock & on-site access › Restriction set (device restrictions in lock mode)**. Each item is *Off*, *When locked* or *Always*. Over REST the values are `off`, `locked` and `always` (`PUT /api/v1/lock/restrictions`, see [Other console endpoints](https://github.com/kahlali/kahlali-sdk/blob/main/docs/en/04-rest.md#other-console-endpoints)). The console lists only the items that take effect on your device.

| Item in the console | Default |
|---|---|
| Block factory reset | Always |
| Block safe-mode boot | Always |
| Block adding users | Always |
| Block app installs | Off |
| Block installs from unknown sources | When locked |
| Block volume changes | Off |
| Disable the status bar | When locked |
| Disable the camera (listed only when the device has a camera) | Off |

In this edition, these are always applied, whatever you set:

| Item in the console | Why |
|---|---|
| Block date and time changes | The container's clock is the host's clock |
| Block tethering and hotspot | The host manages the network |
| Block screen timeout changes (while the local screen is on) | Set by Kahlali: the screen stays on |
| Block system language changes in Android settings | Set in the console |
| Block location changes in Android settings | Set by Kahlali |
| Block network reset in Android settings | Kahlali applies its network settings again |

The console also lists **Block debugging features**, but you cannot set it there. adb and developer options follow the console's USB debugging setting and developer mode.
