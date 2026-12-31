import 'package:consent_kit/consent_kit.dart';
import 'package:consent_kit/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(ConsentKit.resetForTesting);

  testWidgets('widgets work in a material_ui app', (tester) async {
    final mock = MockConsentPlatform()
      ..setCanRequestAds(true)
      ..setPrivacyOptionsRequired(true);
    await ConsentKit.initialize(platform: mock);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          appBar: AppBar(actions: const [PrivacyOptionsButton()]),
          body: AdGate(builder: (_) => const Text('ad')),
        ),
      ),
    );
    await tester.longPress(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(find.text('Privacy options'), findsOneWidget);

    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(mock.showPrivacyOptionsCallCount, 1);
    expect(find.text('ad'), findsOneWidget);
    // The app's own theme styles the button.
    expect(tester.widget<IconButton>(find.byType(IconButton)).color, isNull);
    expect(tester.takeException(), isNull);
  });
}
