# Changelog

All notable changes to this project will be documented in this file.

## [1.0.0]

### Added

- `ConsentKit.bootstrap()` - Google's UMP sequence without blocking `runApp`.
  It does not throw: failures are reported in `ConsentKitResult.error` and
  retried (`ConsentKitConfig.retryDelays`).
- Ads are enabled at once when UMP still allows them from a previous session.
- Consent and privacy options forms are never cut off by a timer. An optional
  `formTimeout` only stops the waiting; the answer is still applied.
- `mobileAdsTimeout`, so a slow Mobile Ads SDK cannot block consent.
- `AdGate` and `guardAdLoad()` - ads load only when UMP allows them.
- `PrivacyOptionsButton` - shows only when UMP requires a privacy entry point.
- `ConsentGate` - optional wrap; app paints immediately (`waitForConsent: true`
  to wait).
- Debug-safe: `testDeviceIds` / `debugGeography` apply only in `kDebugMode`.
- Web / desktop no-op - ads stay off instead of throwing.
- `package:consent_kit/testing.dart` with `MockConsentPlatform`.
- Built on `material_ui`; requires Flutter 3.47 and `google_mobile_ads` 5.3.0
  or newer. Widgets also work inside a legacy `MaterialApp`.
