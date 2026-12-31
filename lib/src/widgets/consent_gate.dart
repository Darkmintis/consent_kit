import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../consent_kit.dart';

/// Boots consent in the background and builds your app immediately.
///
/// Matches Google's sample: the UI starts now, UMP may show a native form,
/// and ads stay off until [ConsentKit.canRequestAds] is true.
///
/// ```dart
/// void main() {
///   WidgetsFlutterBinding.ensureInitialized();
///   runApp(
///     ConsentGate(
///       config: ConsentKitConfig(
///         testDeviceIds: ['YOUR_TEST_DEVICE_ID'],
///         debugGeography: ConsentKitDebugGeography.eea,
///       ),
///       child: const MyApp(),
///     ),
///   );
/// }
/// ```
///
/// Set [waitForConsent] to `true` only if you want a loading screen before
/// the app (not recommended - it delays first paint).
class ConsentGate extends StatefulWidget {
  /// The app to show. Prefer this over [builder].
  final Widget? child;

  /// Builds the real app. Ignored when [child] is set.
  final WidgetBuilder? builder;

  /// Optional ConsentKit configuration.
  final ConsentKitConfig? config;

  /// When `true`, holds [child] until consent finishes.
  ///
  /// Defaults to `false` (Google's recommended model).
  final bool waitForConsent;

  /// Shown while consent is initializing when [waitForConsent] is `true`.
  ///
  /// Must include its own [Directionality] (or a [MaterialApp]) if you pass a
  /// custom widget. The default is a centered spinner.
  final Widget? loading;

  /// Shown when [waitForConsent] is `true`, gathering failed and ads are not
  /// allowed. When `null`, the app is shown with ads off.
  final Widget Function(BuildContext context, Object error, VoidCallback retry)?
  errorBuilder;

  /// Called after initialize finishes, unless [onError] is called instead.
  final void Function(ConsentKitResult result)? onReady;

  /// Called when gathering fails and ads cannot be requested.
  ///
  /// When [waitForConsent] is `false`, the app still shows; ads stay off.
  final void Function(Object error)? onError;

  /// Test-only platform override. Do not pass this in production.
  final ConsentPlatform? platform;

  /// Creates a gate that starts consent gathering.
  const ConsentGate({
    super.key,
    this.child,
    this.builder,
    this.config,
    this.waitForConsent = false,
    this.loading,
    this.errorBuilder,
    this.onReady,
    this.onError,
    this.platform,
  }) : assert(
         child != null || builder != null,
         'ConsentGate requires child or builder.',
       );

  @override
  State<ConsentGate> createState() => _ConsentGateState();
}

class _ConsentGateState extends State<ConsentGate> {
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  Widget _app(BuildContext context) {
    return widget.child ?? widget.builder!(context);
  }

  Future<void> _bootstrap() async {
    if (!_loading || _error != null) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    final result = await ConsentKit.bootstrap(
      config: widget.config,
      platform: widget.platform,
    );
    if (!mounted) return;
    final error = result.canRequestAds ? null : result.error;
    if (error != null) {
      widget.onError?.call(error);
    } else {
      widget.onReady?.call(result);
    }
    setState(() {
      _error = error;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.waitForConsent) {
      return _app(context);
    }

    if (_loading) {
      return widget.loading ??
          const Directionality(
            textDirection: TextDirection.ltr,
            child: ColoredBox(
              color: Color(0xFFF7F7F7),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
    }

    final error = _error;
    final errorBuilder = widget.errorBuilder;
    if (error == null || errorBuilder == null) return _app(context);

    // An automatic retry may succeed while the error screen is showing.
    return ListenableBuilder(
      listenable: ConsentKit.listenable,
      builder: (context, _) => ConsentKit.canRequestAds
          ? _app(context)
          : errorBuilder(context, error, () => unawaited(_bootstrap())),
    );
  }
}
