# ConsentKit example

A small app that demonstrates Google UMP consent flow with ads.

```bash
cd example
flutter pub get
flutter run
```

1. App starts and `ConsentKit.bootstrap()` runs in the background
2. Consent form appears if required (EU devices)
3. Banner ad loads inside `AdGate` once consent allows
4. Privacy options button shows when UMP requires it
5. Reset button clears consent state for re-testing

**Note:** Add your AdMob test device ID in the input field for testing.
