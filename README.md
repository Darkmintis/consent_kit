<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/darkmintis/consent_kit/main/assets/logo-dark.svg">
  <img alt="ConsentKit" src="https://raw.githubusercontent.com/darkmintis/consent_kit/main/assets/logo-light.svg" width="320">
</picture>

# consent_kit

**Google UMP consent for Flutter AdMob in three lines:** start the app immediately, gather consent in the background, and load ads only when UMP says you can.

[![pub package](https://img.shields.io/pub/v/consent_kit.svg)](https://pub.dev/packages/consent_kit)
[![Flutter](https://img.shields.io/badge/Platform-Flutter-02569B?logo=flutter)](https://flutter.dev)
[![Android](https://img.shields.io/badge/Android-3DDC84?logo=android)](https://developer.android.com)
[![iOS](https://img.shields.io/badge/iOS-000000?logo=apple)](https://developer.apple.com/ios)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

---

## Why ConsentKit

`google_mobile_ads` already ships the UMP API, and you can use it directly. It is callback based, so every app ends up writing the same orchestration around it. ConsentKit is that orchestration and nothing else:

- One `bootstrap()` call that runs Google's UMP sequence and never throws.
- Ads are allowed straight away when UMP still permits them from a previous session.
- The form is never cut off by a timer: the user's answer is applied however long it takes.
- Failed attempts (for example an offline first launch) are retried automatically.
- `AdGate`, `guardAdLoad` and a `PrivacyOptionsButton` for your widgets.
- A mock platform in `package:consent_kit/testing.dart` for your tests.

It does not load or cache ads for you. If you want a whole ad stack rather than consent only, look at packages such as `ad_flow` or `flutter_admob_kit`.

---

## Installation

Requires Flutter 3.47 or newer.

```yaml
dependencies:
  consent_kit: ^1.0.0
  google_mobile_ads: ">=5.3.0 <10.0.0"
  material_ui: ^1.14.0 # used by the quickstart below
```

```bash
flutter pub get
```

### Platform setup (required for ads)

**Android** - `android/app/src/main/AndroidManifest.xml`:

```xml
<manifest>
  <application>
    <meta-data
      android:name="com.google.android.gms.ads.APPLICATION_ID"
      android:value="ca-app-pub-xxxxxxxxxxxxxxxx~yyyyyyyyyy"/>
  </application>
</manifest>
```

**iOS** - `ios/Runner/Info.plist`:

```xml
<key>GADApplicationIdentifier</key>
<string>ca-app-pub-xxxxxxxxxxxxxxxx~yyyyyyyyyy</string>
<key>NSUserTrackingUsageDescription</key>
<string>This identifier will be used to deliver personalized ads.</string>
```

Create these in [AdMob Privacy & messaging](https://support.google.com/admob/answer/10113207):

1. A GDPR user messaging (UMP) message for your app.
2. An IDFA / App Tracking Transparency message for iOS. UMP presents ATT when that message exists. This package does not add a second ATT prompt.

---

## Quick start

```dart
import 'package:consent_kit/consent_kit.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ConsentKit.bootstrap();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          title: const Text('My App'),
          actions: const [PrivacyOptionsButton()],
        ),
        body: AdGate(
          builder: (context) => const Text('Load your banner here'),
        ),
      ),
    );
  }
}
```

Apps still on `package:flutter/material.dart` can use the widgets too; no compatibility bridge is needed.

Debug-only (ignored in release):

```dart
ConsentKit.bootstrap(
  config: const ConsentKitConfig(
    testDeviceIds: ['YOUR_TEST_DEVICE_ID'],
    debugGeography: ConsentKitDebugGeography.eea,
  ),
);
```

### Load ads safely

```dart
await ConsentKit.guardAdLoad(() => banner.load());
```

Or wrap the widget:

```dart
AdGate(
  builder: (context) => MyBannerAd(),
)
```

### Optional: wrap with `ConsentGate`

Same as calling `bootstrap()` in `main`. The app still builds immediately.

```dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ConsentGate(
      child: const MyApp(),
    ),
  );
}
```

Set `waitForConsent: true` only if you want a spinner before first paint. Pass `errorBuilder` to show your own screen when consent fails and ads are not allowed; without it the app is shown with ads off.

---

## When things go wrong

`bootstrap()` completes normally; look at the result.

```dart
final result = await ConsentKit.bootstrap();
if (result.error != null) {
  debugPrint('Consent: ${result.error}, ads allowed: ${result.canRequestAds}');
}
```

| Situation | What happens |
|-----------|--------------|
| Offline, consent given earlier | UMP still allows ads; `recoveredFromError` is `true` |
| Offline on first launch | Ads stay off; retried after 5s, 20s and 60s, and again if you call `bootstrap()` |
| User takes a long time on the form | ConsentKit waits |
| `formTimeout` set and passed | The result reports an error; the form stays up and the answer is applied when it closes |
| `MobileAds.initialize()` is slow | ConsentKit stops waiting after `mobileAdsTimeout` |

---

## API reference

### `ConsentKit.bootstrap()` / `initialize()`

```dart
static Future<ConsentKitResult> bootstrap({
  ConsentKitConfig? config,
  ConsentPlatform? platform, // tests only
})
```

Google-recommended flow:

1. `requestConsentInfoUpdate` (ads allowed by a previous session are enabled meanwhile)
2. `loadAndShowConsentFormIfRequired`
3. Refresh status / `canRequestAds` / privacy-options requirement
4. `MobileAds.instance.initialize()` when ads are allowed (default)

On web and desktop, uses a stub: `canRequestAds` stays `false`.

### `ConsentKitResult`

| Field | Meaning |
|-------|---------|
| `status` | `obtained` / `notRequired` / `required` / `unknown` |
| `canRequestAds` | UMP says ads may be requested |
| `isPrivacyOptionsRequired` | App must show a privacy entry point |
| `error` | Why gathering failed, or `null` |
| `recoveredFromError` | It failed, but ads are still allowed |

### Other APIs

| API | Description |
|-----|-------------|
| `canRequestAds` | Sync. `false` until UMP allows ads |
| `guardAdLoad(load)` | Asks UMP, then runs `load` only when ads are allowed |
| `ready` | Future that completes when bootstrap finishes |
| `listenable` | Rebuild widgets when consent changes |
| `refreshCanRequestAds()` | Live async check; notifies listeners |
| `consentStatus` | Async status (`null` if not checked yet) |
| `isPrivacyOptionsRequired()` | Async privacy entry-point check |
| `privacyOptionsRequired` | Sync cached value |
| `showPrivacyOptions()` | Present the privacy form |
| `initializeMobileAds()` | Init ads if allowed |
| `resetConsent()` | Dev/test reset (then `bootstrap` again) |
| `isInitialized` / `lastResult` | State helpers |

### `ConsentKitConfig`

| Field | Default | Notes |
|-------|---------|-------|
| `testDeviceIds` | `null` | Debug only |
| `debugGeography` | `null` | Debug only (`eea` / `notEea`) |
| `tagForUnderAgeOfConsent` | `null` | TFUA |
| `initializeMobileAds` | `true` | Init Mobile Ads after consent |
| `infoUpdateTimeout` | 10s | |
| `formTimeout` | `null` | `null` waits for the user |
| `mobileAdsTimeout` | 10s | |
| `retryDelays` | 5s, 20s, 60s | Empty list turns retries off |

### Widgets

- **`ConsentGate`** - starts bootstrap; shows your app immediately.
- **`AdGate`** - builds its child only when ads are allowed.
- **`PrivacyOptionsButton`** - privacy entry point; hidden when not required.

### Exceptions

| Exception | When |
|-----------|------|
| `ConsentKitException` | Reported in `ConsentKitResult.error` |
| `ConsentKitNotInitializedException` | `ready` / `resetConsent` before bootstrap |
| `ConsentKitUnsupportedPlatformException` | Only if you call `assertSupportedPlatform()` on web/desktop |

---

## Debug mode

In debug builds only, ConsentKit applies `testDeviceIds` and `debugGeography`, and logs with `[ConsentKit]`.

Release builds ignore those settings at the API level - safe to leave in source.

```
[ConsentKit] Test device IDs: [ABCD-1234]
```

---

## Testing

```dart
import 'package:consent_kit/consent_kit.dart';
import 'package:consent_kit/testing.dart';

test('handles ads not allowed', () async {
  final mock = MockConsentPlatform()
    ..setCanRequestAds(false)
    ..setCachedStatus(ConsentKitStatus.required);

  await ConsentKit.bootstrap(platform: mock);

  expect(ConsentKit.canRequestAds, isFalse);
});
```

---

## Example

```bash
cd example
flutter run
```

Run on an **Android or iOS** device/emulator (not Chrome). The demo:

1. Calls `bootstrap()` and shows **gathering** while UMP runs.
2. Presents the native consent form when EEA applies (or when you force it).
3. Updates live status (`canRequestAds`, privacy options, recovered-from-error).
4. Loads a Google **test banner** inside `AdGate` only after ads are allowed.
5. Lets you paste a hashed test device ID and tap **Reset and show form again**.

Debug geography is EEA. UMP only honors that on a registered test device. Copy the hashed ID from logcat / Xcode (the `ConsentDebugSettings` / `UMPDebugSettings` line), paste it in the demo, then reset.

---

## Limitations

- Only loads you route through `AdGate` or `guardAdLoad` are gated. Check your other ad code.
- The message and its choices are configured in AdMob, not in this package.
- Google's sample AdMob ids may have no consent message attached; use your own app id to test the real form.
- Using this package does not by itself make an app compliant; it is not legal advice.

---

## Platform support

| Platform | Support |
|----------|---------|
| Android | Full |
| iOS | Full (add ATT usage string; UMP shows ATT if you create an IDFA message in AdMob) |
| Web / desktop | No-op - ads stay off |

---

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT. See [LICENSE](LICENSE).
