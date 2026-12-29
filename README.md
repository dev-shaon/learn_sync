# LearnSync

A Flutter app for students with unstable internet. Courses, lessons and
progress stay on the device, and videos can be downloaded to watch offline.

## Features
- Login with secure token storage
- Enrolled courses and lessons, available offline
- Video streaming, resume and offline downloads
- Progress saved on the device and synced later
- Clear loading, offline and error states

## Run
Needs Flutter with Dart 3.13.7 or newer (built with Flutter 3.47.9).

```sh
flutter pub get
flutter run
```

Test account: `student@lms.test` / `password123`

## Test and build
```sh
flutter test
flutter build apk --release
```

## Tech
Riverpod, Dio, Drift, go_router. Feature-first structure with `data`, `domain`
and `presentation` layers.

## Known limitations
- No notes or bookmarks
- Downloads run only while the app is open and may use mobile data
- Each app start re-reads all synced changes
- Token refresh is tested with a fake server only
- The APK is signed with the debug key