// A host app that still uses the SDK's Material library.
// ignore_for_file: deprecated_member_use
import 'package:consent_kit/consent_kit.dart';
import 'package:consent_kit/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(ConsentKit.resetForTesting);

  testWidgets('widgets work in a legacy MaterialApp', (tester) async {
    final mock = MockConsentPlatform()
      ..setCanRequestAds(true)
      ..setPrivacyOptionsRequired(true);
    await ConsentKit.initialize(platform: mock);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          appBar: AppBar(
            iconTheme: const IconThemeData(color: Colors.amber),
            actionsIconTheme: const IconThemeData(color: Colors.amber),
            actions: const [PrivacyOptionsButton()],
          ),
          body: AdGate(builder: (_) => const Text('ad')),
        ),
      ),
    );
    final icon = find.byIcon(Icons.privacy_tip_outlined);
    expect(icon, findsOneWidget);
    // Follows the legacy app bar's icon color, so it stays visible.
    expect(IconTheme.of(tester.element(icon)).color, Colors.amber);

    await tester.longPress(icon);
    await tester.pumpAndSettle();
    expect(find.text('Privacy options'), findsOneWidget);

    await tester.tap(icon);
    await tester.pumpAndSettle();
    expect(mock.showPrivacyOptionsCallCount, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ConsentGate loading spinner works above a legacy app', (
    tester,
  ) async {
    final mock = MockConsentPlatform()..setCanRequestAds(true);
    await tester.pumpWidget(
      ConsentGate(
        platform: mock,
        waitForConsent: true,
        child: const MaterialApp(home: Text('app')),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.text('app'), findsOneWidget);
  });
}
