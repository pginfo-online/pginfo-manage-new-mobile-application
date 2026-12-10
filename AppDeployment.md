### IOS UPDATE GUIDE

1) Choose the release and build numbers. Your pubspec.yaml currently says 1.0.3+32. For example, if build 32 is your latest uploaded build, you could use 1.0.4+33. Check App Store Connect first and choose an unused, higher build number.

2) 
flutter pub get
flutter build ios --release --build-name=1.0.4 --build-number=33


3) 
open Terminal in the mobile folder and run:

open ios/Runner.xcworkspace

### PLAYSTORE UPDATE GUIDE

