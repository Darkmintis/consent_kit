import 'consent_platform.dart';

/// Snapshot of consent state after [ConsentKit.initialize] completes.
class ConsentKitResult {
  /// Current consent status from Google UMP.
  final ConsentKitStatus status;

  /// Whether the app may request ads under the current consent state.
  ///
  /// Backed by UMP's `canRequestAds()` — not a local guess from [status].
  final bool canRequestAds;

  /// Whether the app must show a privacy-options entry point (EU messages).
  final bool isPrivacyOptionsRequired;

  /// `true` when consent gathering hit an error but a previous session still
  /// allows ads (Google's recommended recovery path).
  final bool recoveredFromError;

  /// Why the last gathering failed, or `null` if it succeeded.
  final Object? error;

  const ConsentKitResult({
    required this.status,
    required this.canRequestAds,
    required this.isPrivacyOptionsRequired,
    this.recoveredFromError = false,
    this.error,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConsentKitResult &&
          other.status == status &&
          other.canRequestAds == canRequestAds &&
          other.isPrivacyOptionsRequired == isPrivacyOptionsRequired &&
          other.recoveredFromError == recoveredFromError &&
          other.error == error;

  @override
  int get hashCode => Object.hash(
    status,
    canRequestAds,
    isPrivacyOptionsRequired,
    recoveredFromError,
    error,
  );

  @override
  String toString() =>
      'ConsentKitResult(status: $status, canRequestAds: $canRequestAds, '
      'isPrivacyOptionsRequired: $isPrivacyOptionsRequired'
      '${recoveredFromError ? ', recoveredFromError: true' : ''})';
}
