import 'dart:async';

import 'package:consent_kit/consent_kit.dart';
import 'package:consent_kit/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Stands in for the native UMP consent information.
class _FakeUmp extends ConsentInformation {
  bool canAds = false;
  bool offline = false;
  int updates = 0;

  /// Holds the info update open until completed.
  Completer<void>? slowUpdate;

  @override
  void requestConsentInfoUpdate(
    ConsentRequestParameters params,
    OnConsentInfoUpdateSuccessListener successListener,
    OnConsentInfoUpdateFailureListener failureListener,
  ) {
    updates++;
    void finish() => offline
        ? failureListener(FormError(errorCode: 2, message: 'offline'))
        : successListener();
    final slow = slowUpdate;
    if (slow == null) {
      finish();
    } else {
      unawaited(slow.future.then((_) => finish()));
    }
  }

  @override
  Future<bool> isConsentFormAvailable() async => true;

  @override
  Future<ConsentStatus> getConsentStatus() async =>
      canAds ? ConsentStatus.obtained : ConsentStatus.required;

  @override
  Future<void> reset() async => canAds = false;

  @override
  Future<bool> canRequestAds() async => canAds;

  @override
  Future<PrivacyOptionsRequirementStatus>
  getPrivacyOptionsRequirementStatus() async =>
      PrivacyOptionsRequirementStatus.required;
}

class _HangingAds extends MockConsentPlatform {
  @override
  Future<void> initializeMobileAds() => Completer<void>().future;
}

const _noAds = ConsentKitConfig(initializeMobileAds: false);

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/google_mobile_ads/ump');
  late _FakeUmp ump;
  // How long the "user" takes to answer a form.
  var userTakes = Duration.zero;
  // What the user's answer does to UMP.
  var answer = true;

  setUp(() {
    ConsentKit.resetForTesting();
    ump = _FakeUmp();
    ConsentInformation.instance = ump;
    userTakes = Duration.zero;
    answer = true;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async {
      await Future<void>.delayed(userTakes);
      ump.canAds = answer;
      return null;
    });
  });

  tearDown(() {
    ConsentKit.resetForTesting();
    debugDefaultTargetPlatformOverride = null;
  });

  // The override must be cleared before a widget test body returns.
  void androidTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await body(tester);
      } finally {
        ConsentKit.resetForTesting();
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  androidTest('a user who reads the form for minutes still gets ads', (
    tester,
  ) async {
    userTakes = const Duration(minutes: 3);
    ConsentKitResult? result;
    var loads = 0;
    unawaited(ConsentKit.bootstrap(config: _noAds).then((r) => result = r));
    unawaited(ConsentKit.guardAdLoad(() => loads++));

    await tester.pump(const Duration(seconds: 45));
    expect(result, isNull);
    expect(loads, 0);
    expect(ConsentKit.canRequestAds, isFalse);

    await tester.pump(const Duration(minutes: 3));
    await tester.pump();
    expect(result!.error, isNull);
    expect(ConsentKit.canRequestAds, isTrue);
    expect(ConsentKit.isInitialized, isTrue);
    expect(loads, 1);
  });

  androidTest('a form that outlives formTimeout is still applied', (
    tester,
  ) async {
    userTakes = const Duration(seconds: 45);
    ConsentKitResult? result;
    unawaited(
      ConsentKit.bootstrap(
        config: const ConsentKitConfig(
          initializeMobileAds: false,
          formTimeout: Duration(seconds: 30),
        ),
      ).then((r) => result = r),
    );

    await tester.pump(const Duration(seconds: 31));
    expect(result!.error, isA<ConsentKitException>());
    expect(result!.canRequestAds, isFalse);

    // Asking again must not present a second form on top of the first.
    unawaited(ConsentKit.bootstrap());
    await tester.pump(const Duration(seconds: 5));
    expect(ump.updates, 1);

    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(ConsentKit.canRequestAds, isTrue);
    expect(ConsentKit.isInitialized, isTrue);
    expect(ConsentKit.lastResult!.error, isNull);
  });

  androidTest('a long privacy options session is applied when it closes', (
    tester,
  ) async {
    ump.canAds = true;
    unawaited(ConsentKit.bootstrap(config: _noAds));
    await tester.pump(const Duration(seconds: 1));
    expect(ConsentKit.canRequestAds, isTrue);

    userTakes = const Duration(seconds: 90);
    answer = false;
    bool? shown;
    unawaited(ConsentKit.showPrivacyOptions().then((v) => shown = v));
    await tester.pump(const Duration(seconds: 60));
    expect(shown, isNull);

    await tester.pump(const Duration(seconds: 31));
    await tester.pump();
    expect(shown, isTrue);
    expect(ConsentKit.listenable.value!.canRequestAds, isFalse);
  });

  androidTest('previous-session consent allows ads while the update runs', (
    tester,
  ) async {
    ump
      ..canAds = true
      ..slowUpdate = Completer<void>();
    ConsentKitResult? result;
    var loads = 0;
    unawaited(ConsentKit.bootstrap(config: _noAds).then((r) => result = r));
    await tester.pump(const Duration(seconds: 1));

    expect(result, isNull);
    expect(ConsentKit.canRequestAds, isTrue);
    unawaited(ConsentKit.guardAdLoad(() => loads++));
    await tester.pump(const Duration(seconds: 1));
    expect(loads, 1);

    ump.slowUpdate!.complete();
    await tester.pump(const Duration(seconds: 1));
    expect(result!.error, isNull);
    expect(ConsentKit.isInitialized, isTrue);
  });

  androidTest('offline first launch does not throw, then retries', (
    tester,
  ) async {
    ump.offline = true;
    final uncaught = <Object>[];
    // The README pattern: the future is ignored.
    runZonedGuarded(
      () => unawaited(ConsentKit.bootstrap(config: _noAds)),
      (e, _) => uncaught.add(e),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(uncaught, isEmpty);
    expect(ConsentKit.lastResult!.error, isA<ConsentKitException>());
    expect(ConsentKit.canRequestAds, isFalse);

    ump.offline = false;
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(ump.updates, 2);
    expect(ConsentKit.canRequestAds, isTrue);
    expect(ConsentKit.lastResult!.error, isNull);
  });

  androidTest('retries stop after retryDelays run out', (tester) async {
    ump.offline = true;
    unawaited(
      ConsentKit.bootstrap(
        config: const ConsentKitConfig(
          retryDelays: [Duration(seconds: 1), Duration(seconds: 1)],
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 2));
    }
    expect(ump.updates, 3);
  });

  androidTest('a hanging Mobile Ads SDK does not block consent', (
    tester,
  ) async {
    final platform = _HangingAds()..setCanRequestAds(true);
    var loads = 0;
    unawaited(ConsentKit.bootstrap(platform: platform));
    unawaited(ConsentKit.guardAdLoad(() => loads++));

    await tester.pump(const Duration(seconds: 25));
    await tester.pump(const Duration(seconds: 25));

    expect(ConsentKit.canRequestAds, isTrue);
    expect(loads, 1);
  });

  androidTest('resetConsent ignores a form answered afterwards', (
    tester,
  ) async {
    userTakes = const Duration(seconds: 45);
    unawaited(
      ConsentKit.bootstrap(
        config: const ConsentKitConfig(
          initializeMobileAds: false,
          formTimeout: Duration(seconds: 30),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 31));
    await ConsentKit.resetConsent();

    await tester.pump(const Duration(seconds: 20));
    expect(ConsentKit.lastResult, isNull);
    expect(ConsentKit.canRequestAds, isFalse);
  });

  test('refreshCanRequestAds notifies listeners', () async {
    final mock = MockConsentPlatform()..setCanRequestAds(true);
    await ConsentKit.initialize(platform: mock);
    var notified = 0;
    ConsentKit.listenable.addListener(() => notified++);

    await ConsentKit.refreshCanRequestAds();
    expect(notified, 0);

    mock.setCanRequestAds(false);
    await ConsentKit.refreshCanRequestAds();
    expect(notified, 1);
    expect(ConsentKit.listenable.value!.canRequestAds, isFalse);
  });

  test('guardAdLoad asks UMP again before loading', () async {
    final mock = MockConsentPlatform()..setCanRequestAds(true);
    await ConsentKit.initialize(platform: mock);
    mock.setCanRequestAds(false);

    var loads = 0;
    expect(await ConsentKit.guardAdLoad(() => loads++), isFalse);
    expect(loads, 0);
  });

  test('allowing ads in privacy options starts Mobile Ads', () async {
    final mock = MockConsentPlatform()..setCanRequestAds(false);
    await ConsentKit.initialize(platform: mock);
    expect(mock.initializeMobileAdsCallCount, 0);

    mock.setCanRequestAds(true);
    await ConsentKit.showPrivacyOptions();

    expect(mock.initializeMobileAdsCallCount, 1);
    expect(ConsentKit.canRequestAds, isTrue);
  });

  testWidgets('ConsentGate shows errorBuilder, then the app after a retry', (
    tester,
  ) async {
    final mock = MockConsentPlatform()
      ..setCanRequestAds(false)
      ..setShouldFailInfoUpdate(true);
    Object? reported;
    await tester.pumpWidget(
      ConsentGate(
        platform: mock,
        waitForConsent: true,
        config: const ConsentKitConfig(retryDelays: []),
        onError: (e) => reported = e,
        errorBuilder: (context, error, retry) => GestureDetector(
          onTap: retry,
          child: const Text('failed', textDirection: TextDirection.ltr),
        ),
        child: const Text('app', textDirection: TextDirection.ltr),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('failed'), findsOneWidget);
    expect(reported, isA<ConsentKitException>());

    mock
      ..setShouldFailInfoUpdate(false)
      ..setCanRequestAds(true);
    await tester.tap(find.text('failed'));
    await tester.pump();
    await tester.pump();
    expect(find.text('app'), findsOneWidget);
  });

  testWidgets('ConsentGate without errorBuilder shows the app on failure', (
    tester,
  ) async {
    final mock = MockConsentPlatform()
      ..setCanRequestAds(false)
      ..setShouldFailInfoUpdate(true);
    await tester.pumpWidget(
      ConsentGate(
        platform: mock,
        waitForConsent: true,
        config: const ConsentKitConfig(retryDelays: []),
        child: const Text('app', textDirection: TextDirection.ltr),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('app'), findsOneWidget);
  });
}
