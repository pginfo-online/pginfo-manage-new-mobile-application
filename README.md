# PgInfo mobile

Flutter client for the PgInfo NestJS API. The app provides five persistent navigation tabs and backend connected property, room, tenant, money, people, and analytics workflows.

## Run

```sh
flutter pub get
dart run build_runner build


adb reverse tcp:3009 tcp:3009
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:3009/api/v1


flutter run --dart-define=API_BASE_URL=https://api.pginfo.space/api/v1



// https://api.pginfo.space/health
```


To run the application in Chrome against the local backend:

```sh
flutter run -d chrome --web-port=3001 --dart-define=API_BASE_URL=http://localhost:3009/api/v1
```

`10.0.2.2` resolves to the development host from the Android emulator. For a physical Android device on the same Wi-Fi, use your computer's LAN IP and port 3009, for example `http://192.168.1.44:3009/api/v1`. For Chrome, make sure the backend's `CORS_ORIGINS` includes `http://localhost:3001`. HTTP is permitted only in Android debug builds; release builds require HTTPS. Start the backend, PostgreSQL, and Redis as described in `../backend/README.md`.



Crash reporting is opt-in through `--dart-define=SENTRY_DSN=...` and `--dart-define=APP_ENVIRONMENT=staging|production`. Production Android signing reads `android/key.properties`; copy `android/key.properties.example` locally or use the secret-driven release workflow. Never commit signing material or provider credentials.

## Verify

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --release --dart-define=API_BASE_URL=https://your-api.example/api/v1
```

See [architecture](docs/architecture.md) for API assumptions and security
decisions, [implementation status](docs/implementation-status.md) for the
environment handoff, and [release verification](docs/verification.md) for the
latest test evidence and artifact checksum.
