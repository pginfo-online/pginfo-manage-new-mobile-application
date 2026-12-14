### IOS UPDATE GUIDE

1) Choose the release and build numbers. Your pubspec.yaml currently says 1.0.3+32. For example, if build 32 is your latest uploaded build, you could use 1.0.4+33. Check App Store Connect first and choose an unused, higher build number.

2) 
flutter pub get
flutter build ios --release --build-name=1.0.6 --build-number=6


3) 
open Terminal in the mobile folder and run:

open ios/Runner.xcworkspace

### PLAYSTORE UPDATE GUIDE

1) 
In pubspec.yaml, update the version and build number, for example:
version: 1.0.6+34

2) From the project root, build the release bundle:

flutter clean
flutter pub get

flutter build appbundle --release --dart-define=API_BASE_URL=https://api.pginfo.space/api/v1


## https://api.pginfo.space/

3) Find the generated file here:

build\app\outputs\bundle\release\app-release.aab