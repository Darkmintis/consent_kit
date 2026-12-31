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

The app uses Google's sample AdMob app and banner ids only. To force the form,
run a debug build, copy the hashed device id that the UMP SDK prints in logcat
(search for `ConsentDebugSettings`), paste it into the app and tap **Reset and
show form again**.
