# Persistent Capture Queue — On-Device Verification

End-to-end test scenarios for the persistent capture queue feature. Run on a real Android device (recommended) or emulator with gallery permission already granted.

**App package:** `dev.fiatcode.klik`
**Permission state:** Verify with `adb shell dumpsys package dev.fiatcode.klik | grep READ_MEDIA_IMAGES` — should show `granted=true`.

---

## 0. Setup

Start a persistent logcat capture filtered to the relevant channels **before** the test. This is the single most useful piece of instrumentation — it captures every diagnostic the app emits and lets you correlate events to your UI actions.

```bash
adb logcat -c   # clear buffer
adb logcat -v time \
  klik.capture_queue:I \
  klik.recovery:I \
  flutter:I \
  *:S \
  > ~/klik-test-$(date +%Y%m%d-%H%M%S).log
```

The `-c` clears the buffer; the filter shows only our two custom `developer.log` channels (`klik.capture_queue`, `klik.recovery`) plus general Flutter output. `*:S` silences everything else.

**Useful while you test:** `adb logcat -v time klik.recovery:I klik.capture_queue:I flutter:I *:S` in a second terminal, live, for real-time observation.

**Useful pre-checks:**

```bash
# Confirm app is installed and gallery permission is granted
adb shell pm list packages | grep fiatcode
adb shell dumpsys package dev.fiatcode.klik | grep READ_MEDIA_IMAGES

# Confirm the app-support dir is empty (clean slate)
adb shell run-as dev.fiatcode.klik sh -c 'ls files/' 2>/dev/null

# Cold-launch once to populate state, then clear manifest for a true first run
adb shell run-as dev.fiatcode.klik sh -c 'rm -f files/pending_captures.json files/pending_captures.json.*'
```

---

## 1. Happy recovery — captures survive a swipe-kill

**What this tests:** In-flight captures written to the manifest are rehydrated on relaunch.

**Steps:**

1. Cold-launch the app: `adb shell am start -n dev.fiatcode.klik/.MainActivity`
2. Wait for the camera UI to appear (~2s).
3. **Capture 3 photos in rapid burst** — tap the shutter 3 times as fast as you can. The "Developing…" indicator should appear and stay visible.
4. **Immediately swipe the app away from recents** while the indicator is still visible. Don't wait for it to clear.
5. Check logcat — you should see (approximately):
   ```
   klik.capture_queue: enqueued cap-1 ...
   klik.capture_queue: enqueued cap-2 ...
   klik.capture_queue: enqueued cap-3 ...
   ```
6. Cold-relaunch: `adb shell am start -n dev.fiatcode.klik/.MainActivity`
7. On relaunch, the log should show:
   ```
   klik.recovery: recoverPendingCaptures: read 3 entries from manifest
   klik.recovery: recoverPendingCaptures: enqueued cap-1 for raw=... style=...
   klik.recovery: recoverPendingCaptures: enqueued cap-2 for raw=... style=...
   klik.recovery: recoverPendingCaptures: enqueued cap-3 for raw=... style=...
   ```
   (Note: the new `cap-1/2/3` IDs are freshly minted by the new process — they don't match the original IDs in the manifest.)
8. **Wait ~20s** for the worker to drain.
9. **Check DCIM/Klik:**
   ```bash
   adb shell ls -la /sdcard/DCIM/Klik/
   ```
   **Expected:** 3 files, all with names matching `Klik_CAP{ts}.jpg` (or `Klik_CAP{ts}.jpg` for styled). **No ` (1)`, ` (2)` suffixes.**
10. **Check the manifest is empty:**
    ```bash
    adb shell run-as dev.fiatcode.klik cat files/pending_captures.json
    ```
    **Expected:** `{"version":1,"captures":[]}`

**Pass criteria:** All 3 photos in DCIM, manifest empty, no duplicates.

---

## 2. Styled recovery — film emulation survives

**What this tests:** Styled captures land as the styled version, not the raw.

**Steps:**

1. Cold-launch. Open settings, pick **Velvia 50** (S1 01) as the style.
2. Capture 2 photos in burst.
3. Swipe-kill during `Developing…`.
4. Cold-relaunch.
5. Wait ~20s.
6. Check DCIM:
   ```bash
   adb shell ls -la /sdcard/DCIM/Klik/
   ```
7. **Pull one of the files and inspect visually** (warmer, more saturated than the raw):
   ```bash
   adb pull /sdcard/DCIM/Klik/Klik_CAP{ts}.jpg /tmp/
   ```
   Open `/tmp/Klik_CAP{ts}.jpg` on your dev machine and compare to a raw photo you took separately.

**Pass criteria:** Both photos in DCIM with the warmer/saturated Velvia look. Manifest empty.

---

## 3. Permission-revoked — recovery handles the prompt correctly

**What this tests:** If the user revokes gallery permission between sessions, the first recovery save triggers the system permission prompt (same as a fresh capture).

**Steps:**

1. Cold-launch. Capture 1 photo. Wait for the status to clear (capture fully complete).
2. Revoke gallery permission:
   ```bash
   adb shell pm revoke dev.fiatcode.klik android.permission.READ_MEDIA_IMAGES
   adb shell pm revoke dev.fiatcode.klik android.permission.READ_MEDIA_VISUAL_USER_SELECTED
   ```
3. Cold-launch. Capture 1 photo. Swipe-kill during `Developing…`.
4. Re-grant the permission:
   ```bash
   adb shell pm grant dev.fiatcode.klik android.permission.READ_MEDIA_IMAGES
   ```
5. Cold-relaunch.
6. **You should see the system permission prompt appear immediately** (the recovery's first `_savePhoto` triggers `requestPermissionExtend()`). Tap "Allow."
7. Wait ~20s.
8. Check DCIM and manifest:
   ```bash
   adb shell ls /sdcard/DCIM/Klik/
   adb shell run-as dev.fiatcode.klik cat files/pending_captures.json
   ```

**Pass criteria:** The recovered photo lands in DCIM. The "Couldn't save photo" toast does NOT appear (the user just granted permission; the retry succeeds). Manifest empty.

---

## 4. **Critical: Idempotency under forced re-recovery (C1 verification)**

**What this tests:** The headline contract — re-saves on recovery must NOT create duplicate files in DCIM.

**The race condition this verifies:** The `PhotoManager.editor.saveImageWithPath` call may not be idempotent on matching titles (a code review of `photo_manager` 3.9.0 found `ContentResolver.insert()` in `IDBUtils.kt:408`, an unconditional insert with no overwrite-on-conflict logic). This scenario forces the race by hand-injecting a stale manifest entry that points to a raw file whose capture has already been saved successfully.

**Steps:**

1. Cold-launch. Capture 1 photo. **Wait for the status to clear** — the capture is fully done, the manifest should be empty.
2. Confirm:
   ```bash
   adb shell ls /sdcard/DCIM/Klik/    # 1 file: Klik_CAP{ts}.jpg
   adb shell run-as dev.fiatcode.klik cat files/pending_captures.json
   # Expected: {"version":1,"captures":[]}
   ```
3. **Note the existing file's name** and find the raw file. The raw file lives in the app's internal cache, exposed via `run-as`:
   ```bash
   adb shell run-as dev.fiatcode.klik ls cache/
   ```
   Look for a `CAP{ts}.jpg` matching the timestamp portion of the DCIM file's name. (If you've cleared cache via the OS, the file may be gone — capture a fresh photo before this test.)
4. **Force-stop the app** (so the manifest can be edited safely):
   ```bash
   adb shell am force-stop dev.fiatcode.klik
   ```
5. **Inject a stale manifest entry** that points to the existing raw file:
   ```bash
   adb shell run-as dev.fiatcode.klik sh -c 'cat > files/pending_captures.json' <<EOF
   {"version":1,"captures":[{"id":"cap-fake","rawJpegPath":"/data/user/0/dev.fiatcode.klik/cache/CAP{ts}.jpg","style":null}]}
   EOF
   ```
   (Substitute the actual raw path from step 3.)
6. **Cold-relaunch:**
   ```bash
   adb shell am start -n dev.fiatcode.klik/.MainActivity
   ```
7. **Watch the log:**
   ```bash
   # In your other terminal
   adb logcat -v time klik.recovery:I flutter:I *:S
   ```
   You should see:
   ```
   klik.recovery: recoverPendingCaptures: read 1 entries from manifest
   klik.recovery: recoverPendingCaptures: enqueued cap-1 for raw=/data/.../CAP{ts}.jpg style=null
   ```
8. **Wait ~10s** for the recovery to re-save.
9. **Check DCIM/Klik:**
   ```bash
   adb shell ls -la /sdcard/DCIM/Klik/
   ```
   - **If C1 is FALSE** (the feature works as documented): still 1 file. The deterministic filename caused `saveImageWithPath` to overwrite the existing row.
   - **If C1 is TRUE** (the bug): 2 files. The original `Klik_CAP{ts}.jpg` plus a duplicate like `Klik_CAP{ts} (1).jpg` (Android MediaStore's auto-rename).

10. **Report the result** by pasting the DCIM listing into the bug report. If 2 files appear, C1 is confirmed.

**Pass criteria:** 1 file in DCIM (the original). If 2 files appear, the feature has the duplicate-on-recovery bug; the spec's headline guarantee does not hold on Android.

---

## 5. Manifest corruption — fail-open with evidence

**What this tests:** A corrupted manifest doesn't break the app.

**Steps:**

1. Cold-launch. Capture 1 photo, wait for completion. (To have a known-good state.)
2. Force-stop:
   ```bash
   adb shell am force-stop dev.fiatcode.klik
   ```
3. Corrupt the manifest:
   ```bash
   adb shell run-as dev.fiatcode.klik sh -c 'echo "not valid json{{{" > files/pending_captures.json'
   ```
4. Cold-relaunch.
5. Check the log:
   ```
   klik.capture_queue: PendingCapturesStore: corrupt manifest, moving aside: ...
   ```
6. Check the manifest file moved aside:
   ```bash
   adb shell run-as dev.fiatcode.klik sh -c 'ls files/'
   ```
   **Expected:** A file named `pending_captures.json.corrupt-{timestamp}` exists, the original `pending_captures.json` is gone (replaced by an empty manifest on next write).

**Pass criteria:** App launches normally. No crash. The corrupt file is moved aside. (It will be overwritten by the next save.)

---

## 6. Stale entry — dropped when raw file is gone

**What this tests:** An entry whose raw file is missing (cache was cleared between sessions) is dropped, not retried forever.

**Steps:**

1. Cold-launch. Capture 1 photo, wait for completion.
2. Force-stop.
3. **Clear the cache** (simulates OS reclaim or user clearing app cache):
   ```bash
   adb shell run-as dev.fiatcode.klik sh -c 'rm -rf cache/*'
   ```
4. Inject a manifest entry pointing to a non-existent raw file:
   ```bash
   adb shell run-as dev.fiatcode.klik sh -c 'cat > files/pending_captures.json' <<EOF
   {"version":1,"captures":[{"id":"cap-stale","rawJpegPath":"/data/user/0/dev.fiatcode.klik/cache/CAP_NONEXISTENT.jpg","style":null}]}
   EOF
   ```
5. Cold-relaunch.
6. Check the log:
   ```
   klik.recovery: recoverPendingCaptures: read 1 entries from manifest
   klik.capture_queue: PendingCapturesStore: dropping cap-stale, raw file gone: ...
   klik.recovery: recoverPendingCaptures: enqueued null for raw=... style=null
   ```
   (`enqueued null` means the soft cap was hit, OR (more likely) `enqueue` returned null because the file was dropped during read.)
7. Check the manifest on next save:
   ```bash
   adb shell run-as dev.fiatcode.klik cat files/pending_captures.json
   ```
   **Expected:** the stale entry is not re-listed.

**Pass criteria:** No crash, no infinite retry. The stale entry is silently dropped.

---

## After the test

- **Stop logcat:** `Ctrl-C` in the terminal running the persistent `adb logcat`.
- **Save the log:** the file is at `~/klik-test-{timestamp}.log` — keep it.
- **Clean up the device's manifest** (optional):
  ```bash
  adb shell run-as dev.fiatcode.klik sh -c 'rm -f files/pending_captures.json files/pending_captures.json.*'
  ```

---

## What to report back

For each scenario:
- **Pass / fail**
- The DCIM listing (paste the output of `adb shell ls -la /sdcard/DCIM/Klik/`)
- The relevant slice of the logcat (paste the `klik.recovery` / `klik.capture_queue` lines)
- The manifest content (paste the output of `adb shell run-as dev.fiatcode.klik cat files/pending_captures.json`)

**Scenario 4 (C1) is the most important** — its outcome determines whether the feature is safe to ship.
