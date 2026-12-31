/// Debug geography options for testing consent flows.
///
/// Only applies in debug mode. In release builds, geography is always
/// determined by the device's actual location via Google UMP.
enum ConsentKitDebugGeography {
  /// Force the device to appear as if it is in the EEA.
  /// Triggers the GDPR consent form even outside the EEA.
  eea,

  /// Force the device to appear as if it is NOT in the EEA.
  /// Useful for testing the non-EU flow while physically in the EEA.
  notEea,
}

/// Configuration for [ConsentKit.initialize] / [ConsentKit.bootstrap].
///
/// Example:
/// ```dart
/// ConsentKit.bootstrap(
///   config: ConsentKitConfig(
///     testDeviceIds: ['YOUR_TEST_DEVICE_ID'],
///     debugGeography: ConsentKitDebugGeography.eea,
///   ),
/// );
/// ```
class ConsentKitConfig {
  /// Test device IDs for debug mode (from logcat / Xcode consoles).
  ///
  /// Only applied when the app is built in debug mode (`kDebugMode`).
  final List<String>? testDeviceIds;

  /// Debug geography to force for consent testing.
  ///
  /// Only applied in debug mode. Ignored in release builds.
  final ConsentKitDebugGeography? debugGeography;

  /// Tag for users under the age of consent (TFUA).
  ///
  /// When `true`, UMP will not request consent from the user.
  final bool? tagForUnderAgeOfConsent;

  /// When `true`, initializes `MobileAds` after consent if ads are allowed.
  ///
  /// Defaults to `true` so a typical AdMob app only calls [ConsentKit.bootstrap].
  /// Set to `false` if you initialize ads yourself.
  final bool initializeMobileAds;

  /// Timeout for the consent-info update request.
  final Duration infoUpdateTimeout;

  /// How long consent gathering waits for the consent form.
  ///
  /// `null` (the default) waits as long as the user needs. With a limit,
  /// gathering completes with an error when it passes, but the form stays on
  /// screen and the user's answer is still applied when it closes.
  final Duration? formTimeout;

  /// How long to wait for `MobileAds` to initialize before carrying on.
  final Duration mobileAdsTimeout;

  /// Delays between automatic retries after gathering failed and ads are not
  /// allowed. Pass an empty list to turn retries off.
  final List<Duration> retryDelays;

  const ConsentKitConfig({
    this.testDeviceIds,
    this.debugGeography,
    this.tagForUnderAgeOfConsent,
    this.initializeMobileAds = true,
    this.infoUpdateTimeout = const Duration(seconds: 10),
    this.formTimeout,
    this.mobileAdsTimeout = const Duration(seconds: 10),
    this.retryDelays = const [
      Duration(seconds: 5),
      Duration(seconds: 20),
      Duration(seconds: 60),
    ],
  });
}
