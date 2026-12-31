# ConsentKit — Real Device Testing Guide

## How to Test GDPR Consent Outside EU

The package has a built-in debug geography option. When you set `debugGeography: ConsentKitDebugGeography.eea`, Google UMP treats your device as if it's in the EEA — consent form appears regardless of your real location.

### Step 1: Get Your Test Device ID

The id is printed by Google's UMP SDK, not by ConsentKit. (The
`[ConsentKit] Test device IDs:` line only repeats the ids you passed in.)

**Android (Logcat):**
1. Run app in debug mode
2. Open Android Studio → Logcat
3. Search for `ConsentDebugSettings` (or run
   `adb logcat | grep ConsentDebugSettings`)
4. Look for: `Use new ConsentDebugSettings.Builder().addTestDeviceHashedId("...")`
5. Copy the hashed device ID

**iOS (Xcode):**
1. Run app in debug mode
2. Open Xcode → Window → Devices and Simulators
3. Select your device → View Device Logs
4. Search for `UMPDebugSettings`
5. Copy the device ID

### Step 2: Configure the Example App

In `example/lib/main.dart`, the config is already set:

```dart
ConsentKitConfig(
  debugGeography: ConsentKitDebugGeography.eea,  // Forces EEA mode
  testDeviceIds: ['YOUR_DEVICE_ID'],             // Your device ID
  initializeMobileAds: true,
)
```

### Step 3: Test Flow

1. Install app on real device
2. Paste test device ID in the text field
3. Tap "Reset and show form again"
4. Consent form should appear over the app
5. Accept or reject consent
6. Check `canRequestAds` status updates
7. Banner ad loads inside `AdGate` if consent allows

---

## Test Scenarios

### Scenario 1: First Launch (Fresh Install)
- [ ] Uninstall app completely
- [ ] Install and launch
- [ ] Consent form appears (EEA debug mode)
- [ ] `canRequestAds` = false before form
- [ ] After accepting: `canRequestAds` = true
- [ ] Banner ad loads
- [ ] `PrivacyOptionsButton` visible in AppBar

### Scenario 2: Consent Rejected
- [ ] Uninstall and reinstall
- [ ] Launch app
- [ ] Consent form appears
- [ ] Reject consent
- [ ] `canRequestAds` = false
- [ ] Banner ad does NOT load
- [ ] `AdGate` shows placeholder

### Scenario 3: Reset and Re-consent
- [ ] App launched with consent accepted
- [ ] Tap "Reset and show form again"
- [ ] Consent form appears again
- [ ] Accept consent
- [ ] `canRequestAds` = true
- [ ] Banner ad loads

### Scenario 4: Privacy Options
- [ ] App launched with consent
- [ ] Tap "Privacy options" button
- [ ] Privacy options form appears
- [ ] Can change consent choices
- [ ] Status updates after closing

### Scenario 5: Error Recovery
- [ ] Turn off internet
- [ ] Launch app
- [ ] No crash — soft fail
- [ ] Turn on internet
- [ ] Tap "Reset and show form again"
- [ ] Works normally

### Scenario 6: Web/Desktop (No-op)
- [ ] Run on Chrome
- [ ] No consent form
- [ ] `canRequestAds` = false
- [ ] No crash — ads stay off
- [ ] App runs normally

### Scenario 7: Multiple Initializations
- [ ] Call `ConsentKit.bootstrap()` twice
- [ ] Second call is skipped (idempotent)
- [ ] No errors
- [ ] Status remains correct

### Scenario 8: Concurrent Bootstrap
- [ ] Call `bootstrap()` from multiple places
- [ ] Only one UMP sequence runs
- [ ] All callers get the same result

---

## What to Log During Testing

```
adb logcat | grep ConsentKit
```

Expected logs:
```
[ConsentKit] Debug geography: ConsentKitDebugGeography.eea
[ConsentKit] Test device IDs: [your-device-id]
[ConsentKit] status=ConsentKitStatus.obtained canRequestAds=true privacyOptionsRequired=true
[ConsentKit] Initialized: ConsentKitResult(...)
[ConsentKit] Mobile Ads SDK initialized.
```

---

## Common Issues

| Issue | Cause | Fix |
|-------|-------|-----|
| Consent form doesn't appear | Wrong device ID | Get correct ID from logcat |
| Consent form doesn't appear | Not in debug mode | Run with `flutter run --debug` |
| `canRequestAds` stays false | Form was rejected | User must accept consent |
| Banner doesn't load | `canRequestAds` = false | Check consent status first |
| Crash on web | Using `ConsentKitImpl` directly | Use `ConsentKit.bootstrap()` (auto-stubs) |
| Timeout error | Slow network | Increase `infoUpdateTimeout` in config; ConsentKit also retries by itself |
