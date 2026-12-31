export 'src/consent_config.dart';
export 'src/consent_exception.dart';
export 'src/consent_platform.dart';
export 'src/consent_result.dart';
export 'src/widgets/ad_gate.dart';
export 'src/widgets/consent_gate.dart';
export 'src/widgets/privacy_options_button.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'src/consent_config.dart';
import 'src/consent_exception.dart';
import 'src/consent_kit_impl.dart';
import 'src/consent_platform.dart';
import 'src/consent_result.dart';
import 'src/stub_consent_platform.dart';

/// The entry point for ConsentKit.
///
/// Google UMP for Flutter AdMob, without a ConsentManager class.
///
/// ## Quick start
///
/// ```dart
/// void main() {
///   WidgetsFlutterBinding.ensureInitialized();
///   ConsentKit.bootstrap();
///   runApp(const MyApp());
/// }
/// ```
///
/// Load ads only through [guardAdLoad] or wrap them in [AdGate].
/// Put [PrivacyOptionsButton] in an AppBar. Debug test-device IDs are ignored
/// in release builds.
class ConsentKit {
  ConsentKit._();

  static ConsentPlatform? _impl;
  static ConsentKitConfig _config = const ConsentKitConfig();
  static bool _initialized = false;
  static Future<ConsentKitResult>? _initializeFuture;
  static Future<bool>? _privacyFuture;
  static Future<bool>? _mobileAdsFuture;
  static bool _formStillOpen = false;
  static Object? _error;
  static Timer? _retryTimer;
  static int _retries = 0;

  // Bumped on reset so that late callbacks from before the reset are ignored.
  static int _generation = 0;

  // Keep an older, slower refresh from overwriting a newer result.
  static int _refreshStarted = 0;
  static int _refreshPublished = 0;

  static final ValueNotifier<ConsentKitResult?> _listenable =
      ValueNotifier<ConsentKitResult?>(null);

  /// Whether consent gathering has succeeded, or failed while a previous
  /// session still allows ads.
  static bool get isInitialized => _initialized;

  /// The latest consent state, or `null` before UMP has answered.
  static ConsentKitResult? get lastResult => _listenable.value;

  /// Completes when consent gathering finishes.
  ///
  /// If [bootstrap] is in flight, waits for it. Otherwise returns [lastResult].
  /// Throws [ConsentKitNotInitializedException] if [bootstrap] has not been
  /// called.
  static Future<ConsentKitResult> get ready async {
    final pending = _initializeFuture;
    if (pending != null) return pending;
    final result = lastResult;
    if (result != null) return result;
    throw ConsentKitNotInitializedException();
  }

  /// Fires whenever consent state changes (init, privacy form, reset).
  ///
  /// Use with [ListenableBuilder], or prefer [AdGate] / [PrivacyOptionsButton].
  static ValueListenable<ConsentKitResult?> get listenable => _listenable;

  /// Hard-resets static state for testing.
  ///
  /// Unlike [resetConsent], this does not call the platform and does not
  /// require prior initialization. Safe to call in `tearDown`.
  @visibleForTesting
  static void resetForTesting() {
    _clearState();
    _impl = null;
    _config = const ConsentKitConfig();
  }

  static void _clearState() {
    _generation++;
    _retryTimer?.cancel();
    _retryTimer = null;
    _retries = 0;
    _initialized = false;
    _initializeFuture = null;
    _privacyFuture = null;
    _mobileAdsFuture = null;
    _formStillOpen = false;
    _error = null;
    _listenable.value = null;
  }

  /// Start consent without blocking [runApp].
  ///
  /// Same work as [initialize]. The returned future never completes with a
  /// consent error, so it is safe to ignore in `main`.
  static Future<ConsentKitResult> bootstrap({
    ConsentKitConfig? config,
    ConsentPlatform? platform,
  }) {
    return initialize(config: config, platform: platform);
  }

  /// Initialize the consent flow (call once per app launch).
  ///
  /// Follows Google's recommended UMP sequence:
  /// 1. `requestConsentInfoUpdate`. Meanwhile, if UMP already allows ads from a
  ///    previous session, ads are enabled without waiting.
  /// 2. `loadAndShowConsentFormIfRequired`
  /// 3. Refresh `canRequestAds` / privacy-options requirement
  /// 4. Initialize Mobile Ads when [ConsentKitConfig.initializeMobileAds] is
  ///    `true` and ads are allowed
  ///
  /// Errors do not throw. They are reported in [ConsentKitResult.error], and
  /// gathering is retried after [ConsentKitConfig.retryDelays] while ads are
  /// not allowed. Calling this again also retries.
  ///
  /// On web and desktop, uses a no-op backend: [canRequestAds] stays `false`.
  ///
  /// Debug settings in [config] are applied only in `kDebugMode`.
  ///
  /// [platform] is for tests only - do not pass it in production.
  static Future<ConsentKitResult> initialize({
    ConsentKitConfig? config,
    ConsentPlatform? platform,
  }) {
    final current = lastResult;
    if (current != null && (_initialized || _formStillOpen)) {
      return Future.value(current);
    }
    final pending = _initializeFuture;
    if (pending != null) return pending;

    _config = config ?? _config;
    _impl = platform ?? _impl ?? _defaultPlatform();
    _retryTimer?.cancel();
    _retries = 0;
    return _startGathering();
  }

  static ConsentPlatform _defaultPlatform() {
    if (ConsentKitImpl.isSupportedPlatform) return ConsentKitImpl();
    _log('${defaultTargetPlatform.name} is not Android/iOS. Ads stay off.');
    return StubConsentPlatform();
  }

  static Future<ConsentKitResult> _startGathering() {
    late final Future<ConsentKitResult> future;
    future = _gatherConsent(_generation).whenComplete(() {
      if (identical(_initializeFuture, future)) _initializeFuture = null;
    });
    return _initializeFuture = future;
  }

  static Future<ConsentKitResult> _gatherConsent(int generation) async {
    final platform = _impl!;
    final config = _config;
    Object? error;
    Future<void>? openForm;

    try {
      final update = platform.requestConsentInfoUpdate(
        debugMode: kDebugMode,
        testDeviceIds: kDebugMode ? config.testDeviceIds : null,
        debugGeography: kDebugMode ? config.debugGeography : null,
        tagForUnderAgeOfConsent: config.tagForUnderAgeOfConsent,
        timeout: config.infoUpdateTimeout,
      );
      unawaited(_allowFromPreviousSession(generation));
      await update;
      // A reset during the update makes the rest of this run obsolete.
      if (generation != _generation) return await _buildResult();
      // Hide ads straight away if the update says consent is now required.
      _error = null;
      unawaited(_refresh(generation));

      final form = platform.loadAndShowConsentFormIfRequired();
      final limit = config.formTimeout;
      if (limit == null) {
        await form;
      } else {
        await form.timeout(
          limit,
          onTimeout: () {
            openForm = form;
            throw ConsentKitException(
              'Consent form still open after ${limit.inSeconds} seconds.',
            );
          },
        );
      }
    } catch (e) {
      error = e is ConsentKitException
          ? e
          : ConsentKitException('Consent initialization failed.', cause: e);
      _log('Consent gathering error: $error');
    }

    if (generation != _generation) return await _buildResult();
    _error = error;
    final result = await _refresh(generation);
    if (generation != _generation) return result;

    _initialized = error == null || result.canRequestAds;
    if (openForm != null) {
      _formStillOpen = true;
      unawaited(_awaitOpenForm(openForm!, generation));
    } else if (!_initialized) {
      _scheduleRetry();
    }
    _log('Initialized: $result');
    return result;
  }

  /// Google: ads may be requested right away when UMP still allows them from a
  /// previous session, without waiting for the update to finish.
  static Future<void> _allowFromPreviousSession(int generation) async {
    // Numbered before the check, so anything newer wins over this result.
    final ticket = ++_refreshStarted;
    if (await _safeCanRequestAds() && generation == _generation) {
      await _refresh(generation, ticket: ticket);
    }
  }

  /// Publishes the outcome of a form that outlived
  /// [ConsentKitConfig.formTimeout].
  static Future<void> _awaitOpenForm(Future<void> form, int generation) async {
    Object? error;
    try {
      await form;
    } catch (e) {
      error = e;
    }
    if (generation != _generation) return;
    _error = error;
    final result = await _refresh(generation);
    if (generation != _generation) return;
    _formStillOpen = false;
    _initialized = error == null || result.canRequestAds;
    if (!_initialized) _scheduleRetry();
  }

  static void _scheduleRetry() {
    final delays = _config.retryDelays;
    if (_retries >= delays.length) return;
    _retryTimer?.cancel();
    _retryTimer = Timer(delays[_retries++], () {
      if (!_initialized && _initializeFuture == null) {
        unawaited(_startGathering());
      }
    });
  }

  /// Reads the live state from UMP, starts Mobile Ads if allowed, and notifies
  /// [listenable] when something changed.
  static Future<ConsentKitResult> _refresh(
    int generation, {
    int? ticket,
  }) async {
    final order = ticket ?? ++_refreshStarted;
    final result = await _buildResult();
    if (generation != _generation) return result;
    if (result.canRequestAds && _config.initializeMobileAds) {
      await _startMobileAds();
    }
    if (generation == _generation && order > _refreshPublished) {
      _refreshPublished = order;
      _listenable.value = result;
    }
    // Hand out the published instance when nothing changed.
    final published = _listenable.value;
    return published == result ? published! : result;
  }

  /// Starts Mobile Ads once. Gives up waiting, but not starting, after
  /// [ConsentKitConfig.mobileAdsTimeout] so a slow SDK cannot block consent.
  static Future<bool> _startMobileAds() {
    final platform = _impl!;
    final start = _mobileAdsFuture ??= () async {
      try {
        await platform.initializeMobileAds();
        return true;
      } catch (e) {
        _log('Mobile Ads init failed: $e');
        _mobileAdsFuture = null;
        return false;
      }
    }();
    return start.timeout(_config.mobileAdsTimeout, onTimeout: () => false);
  }

  /// Whether the app can request ads (synchronous, cached).
  ///
  /// Safe before [initialize]: returns `false` until UMP confirms ads.
  static bool get canRequestAds => lastResult?.canRequestAds ?? false;

  /// Refresh and return whether ads may be requested (async, live from UMP).
  ///
  /// Notifies [listenable] if the value changed. Returns `false` before
  /// [bootstrap].
  static Future<bool> refreshCanRequestAds() async {
    if (_impl == null) return false;
    final result = await _refresh(_generation);
    return result.canRequestAds;
  }

  /// The current consent status.
  ///
  /// Returns `null` if consent has not been checked yet or the lookup fails.
  static Future<ConsentKitStatus?> get consentStatus async {
    if (_impl == null || lastResult == null) return null;
    try {
      return await _impl!.getConsentStatus();
    } catch (_) {
      return null;
    }
  }

  /// Whether a privacy-options entry point must be shown (EU requirement).
  ///
  /// Use this to show/hide a settings button. Prefer [PrivacyOptionsButton]
  /// which handles this automatically.
  ///
  /// Returns `false` if consent has not been checked yet.
  static Future<bool> isPrivacyOptionsRequired() async {
    if (_impl == null || lastResult == null) return false;
    return _safePrivacyRequired();
  }

  /// Cached privacy-options requirement (sync).
  ///
  /// Returns `false` when unknown / not yet cached.
  static bool get privacyOptionsRequired =>
      lastResult?.isPrivacyOptionsRequired ?? false;

  /// Show the privacy options form and wait until the user closes it.
  ///
  /// Returns `true` if the form was presented successfully.
  /// Returns `false` if consent is not ready or the form was not shown.
  static Future<bool> showPrivacyOptions() {
    return _privacyFuture ??= _showPrivacyOptions().whenComplete(() {
      _privacyFuture = null;
    });
  }

  static Future<bool> _showPrivacyOptions() async {
    final pending = _initializeFuture;
    if (pending != null) await pending;
    if (_impl == null || lastResult == null) return false;

    final generation = _generation;
    var shown = false;
    try {
      shown = await _impl!.showPrivacyOptionsForm();
    } catch (e) {
      _log('Privacy options form failed: $e');
    }
    if (generation != _generation) return shown;
    // The user may have changed their choice even if the SDK reports an error.
    if (shown) _error = null;
    await _refresh(generation);
    if (shown && generation == _generation) _initialized = true;
    return shown;
  }

  /// Reset the consent state (development / testing only).
  ///
  /// After calling this, [initialize] must be called again.
  static Future<void> resetConsent() async {
    if (_impl == null) {
      throw ConsentKitNotInitializedException();
    }
    await _impl!.resetConsent();
    _clearState();
  }

  /// Initialize Mobile Ads if consent allows and it hasn't been initialized yet.
  ///
  /// Returns `false` when [canRequestAds] is `false` or the SDK failed to start
  /// within [ConsentKitConfig.mobileAdsTimeout].
  static Future<bool> initializeMobileAds() async {
    if (_impl == null || !canRequestAds) return false;
    return _startMobileAds();
  }

  /// Runs [loadAd] only when UMP allows ad requests.
  ///
  /// If [bootstrap] / [initialize] is still running and ads are not allowed
  /// yet, waits for it. Returns `true` when [loadAd] ran, `false` when ads are
  /// not allowed.
  ///
  /// ```dart
  /// await ConsentKit.guardAdLoad(() => banner.load());
  /// ```
  static Future<bool> guardAdLoad(FutureOr<void> Function() loadAd) async {
    final pending = _initializeFuture;
    if (!canRequestAds && pending != null) await pending;
    if (!canRequestAds) return false;
    // Ask UMP again right before loading.
    if (!await refreshCanRequestAds()) return false;
    await loadAd();
    return true;
  }

  static Future<ConsentKitResult> _buildResult() async {
    final results = await Future.wait([
      _safeGetConsentStatus(),
      _safeCanRequestAds(),
      _safePrivacyRequired(),
    ]);
    final canRequestAds = results[1] as bool;
    final error = _error;
    return ConsentKitResult(
      status: results[0] as ConsentKitStatus,
      canRequestAds: canRequestAds,
      isPrivacyOptionsRequired: results[2] as bool,
      recoveredFromError: error != null && canRequestAds,
      error: error,
    );
  }

  static Future<ConsentKitStatus> _safeGetConsentStatus() async {
    try {
      return await _impl!.getConsentStatus();
    } catch (_) {
      return _impl?.cachedStatus ?? ConsentKitStatus.unknown;
    }
  }

  static Future<bool> _safeCanRequestAds() async {
    try {
      return await _impl!.canRequestAds();
    } catch (_) {
      return _impl?.cachedCanRequestAds ?? false;
    }
  }

  static Future<bool> _safePrivacyRequired() async {
    try {
      return await _impl!.isPrivacyOptionsRequired();
    } catch (_) {
      return _impl?.cachedPrivacyOptionsRequired ?? false;
    }
  }

  static void _log(String message) {
    if (kDebugMode) debugPrint('[ConsentKit] $message');
  }

  /// Throws [ConsentKitUnsupportedPlatformException] on web and desktop.
  @visibleForTesting
  static void assertSupportedPlatform() {
    ConsentKitImpl.assertSupportedPlatform();
  }
}
