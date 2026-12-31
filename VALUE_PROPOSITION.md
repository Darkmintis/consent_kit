# ConsentKit — Why Use It?

## Raw UMP vs ConsentKit

### Without ConsentKit (Raw Google UMP)

```dart
import 'package:google_mobile_ads/google_mobile_ads.dart';

// 1. You must write Completer wrappers for EVERY callback-based method
// 2. You must add timeouts yourself (UMP has none)
// 3. You must chain 4 calls in correct order
// 4. You must handle errors and recover from failures
// 5. You must cache state for sync reads
// 6. You must guard every ad load with consent checks
// 7. You must build a privacy options button
// 8. You must handle web/desktop gracefully
// 9. You must prevent debug config leaking to release
// 10. You must build loading/error UX

// ~150-300 lines of boilerplate per app
```

### With ConsentKit (3 lines)

```dart
import 'package:consent_kit/consent_kit.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ConsentKit.bootstrap();  // That's it.
  runApp(const MyApp());
}

// In any widget:
AdGate(
  builder: (context) => MyBannerAd(),
  placeholder: AdPlaceholder(),
)

// In AppBar:
PrivacyOptionsButton()

// Before loading ad:
await ConsentKit.guardAdLoad(() => bannerAd.load());
```

---

## Feature Comparison

| Feature | Raw UMP | ConsentKit |
|---------|---------|------------|
| Callback → Future conversion | Write yourself | Built-in |
| Timeouts (info update, optional form wait) | Write yourself | Built-in |
| 4-step UMP sequence | Remember correct order | Automatic |
| Error recovery (previous session) | Write yourself | Built-in |
| Sync `canRequestAds` getter | Manage your own flag | Built-in |
| State caching | Write yourself | Built-in |
| Reactive `ValueNotifier` | Write yourself | Built-in |
| Web/desktop no-op | Crash or write stubs | Automatic |
| Debug geography test mode | Setup yourself | 1 config field |
| Debug device ID | Setup yourself | 1 config field |
| `AdGate` widget | Write yourself | Built-in |
| `ConsentGate` widget | Write yourself | Built-in |
| `PrivacyOptionsButton` widget | Write yourself | Built-in |
| `guardAdLoad()` utility | Write yourself | Built-in |
| Typed exceptions | Handle `FormError` strings | Built-in |
| Mobile Ads auto-init | Write yourself | Built-in |
| `resetConsent()` for testing | Write yourself | Built-in |
| Idempotent initialization | Write yourself | Built-in |
| Concurrent call dedup | Write yourself | Built-in |

---

## Lines of Code Saved

| Component | Raw UMP | ConsentKit | Saved |
|-----------|---------|------------|-------|
| Completer wrappers (4 methods) | ~80 lines | 0 | 80 |
| Timeout logic | ~40 lines | 0 | 40 |
| UMP sequence orchestration | ~60 lines | 0 | 60 |
| Error recovery | ~30 lines | 0 | 30 |
| State caching + sync reads | ~40 lines | 0 | 40 |
| Ad load guarding | ~20 lines | 0 | 20 |
| Privacy options button | ~40 lines | 0 | 40 |
| Web/desktop stub handling | ~30 lines | 0 | 30 |
| Debug config safety | ~15 lines | 0 | 15 |
| Loading/error UX | ~50 lines | 0 | 50 |
| **Total** | **~405 lines** | **~15 lines** | **~390 lines** |

---

## Real Problems Solved

### Problem 1: UMP Callbacks Don't Compose
Raw UMP uses `(onSuccess, onError)` callbacks. You need `Completer` for every call. ConsentKit wraps all 4 methods into Futures.

### Problem 2: UMP Has No Timeouts
`requestConsentInfoUpdate` can hang forever. ConsentKit adds a timeout for the info update (10s) and waits for the user on forms.

### Problem 3: Wrong Order = Silent Failure
The 4-step sequence must be: `requestConsentInfoUpdate` → `loadAndShowConsentFormIfRequired` → refresh caches → init MobileAds. Get it wrong and ads silently don't load.

### Problem 4: Error Recovery is Tricky
Google recommends: on error, check `canRequestAds` from previous session. Most devs don't do this and crash instead. ConsentKit handles it automatically.

### Problem 5: Scattered Consent Checks
Without `guardAdLoad()`, you write `if (canRequestAds) { loadAd(); }` at every ad load site. ConsentKit centralizes this.

### Problem 6: Web/Desktop Crashes
Raw UMP throws on unsupported platforms. ConsentKit uses `StubConsentPlatform` — same `main()` runs everywhere.

### Problem 7: Debug Config Leaks to Release
Forget `kDebugMode` check and your test device IDs ship to production. ConsentKit applies debug config only in debug mode.

---

## Who Should Use ConsentKit

- Any Flutter app using AdMob
- Apps that need GDPR consent
- Apps targeting EU users
- Cross-platform apps (Android + iOS + Web)
- Teams that want simple, correct consent without boilerplate

## Who Should NOT Use ConsentKit

- Apps not using ads
- Apps not targeting EU
- Apps that already have a custom consent implementation
