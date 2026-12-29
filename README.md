# LearnSync

A Flutter app for students with an unstable internet connection. Enrolled
courses, lessons and progress stay on the device, and lesson videos can be
downloaded and watched offline.

## The problem and the decisions

The brief describes students with unstable internet who are interrupted, lose
their progress or cannot reach the lessons they bought. More features would not
help them, so the work went into making the existing journey dependable: open a
course, watch a lesson, stop, and continue later.

| Student problem | Decision |
| --- | --- |
| The app is useless without internet | The local database is what the screens show. The server only updates it, so a failed request never empties a screen. |
| Progress gets lost | Progress is written to the device first and sent later. Each change has its own ID and stays in a queue until the server applied it. |
| Videos stop on a weak connection | Adaptive streaming, a saved position, and an automatic reload when the connection returns. |
| Lessons cannot be watched offline | Real downloads that continue after a lost connection, one at a time, so the first video is ready sooner. |
| Errors are confusing | Each failure becomes one short message with a next step. |

Trade-offs:

- **The newest change wins** when two devices disagree. It is simple and matches
  how the server behaves, but a wrong device clock can pick the wrong one.
- **Logout keeps the data for the same student,** so an accidental logout costs
  nothing. Another account on the same phone starts empty.
- **Downloads run only while the app is open.** A background service would be
  better, but needs more testing on real devices than the time allowed.
- **Exam preparation, notes and bookmarks were left out** to get the basics
  right first.

## What works

- **Login:** the access token is kept in secure storage and refreshed when it
  expires.
- **Profile and logout:** tap the profile on Home. Logout also works offline.
  Progress and downloads stay on the device for the same student and are deleted
  when another account logs in.
- **Courses and lessons:** the enrolled courses and their lessons come from the
  API and are stored in a local database. Stored data shows at once and updates
  in the background.
- **Progress:** the video position is saved every 5 seconds while playing, and
  on pause, seek and leaving the screen. It is still there after a restart.
- **Progress sync:** progress waits in a local queue and goes to the server
  while watching, when the connection returns, at the next start and before a
  logout. It leaves the queue only after the server applied it. Progress from
  other devices comes back after a login; the newest change wins.
- **Video:** plays the adaptive (HLS) stream and falls back to the MP4 file.
  When the connection returns after an error, the video reloads by itself from
  the same position.
- **Reading lessons:** the text is stored with the lesson and also opens offline.
  Markdown headings, bullets and bold text are supported; links and pictures
  are not.
- **Course pictures:** downloaded once and kept on the device.
- **Downloads:** videos are saved as files and play without internet. A download
  that loses its connection continues from the bytes it already has, also after
  the app was closed.
- **Loading, offline and error states:** failed requests show a clear message
  and a way to try again.

## What is not done

- "Mark as completed" is kept on the device, but the server does not store it
  from the sync request yet. After a reinstall or on another device the lesson
  can show as not completed. The video position does sync.
- Notes and bookmarks are not in the app.
- A full sync reads all changes again at every start instead of remembering the
  last cursor.
- Downloads run only while the app is running. Android may stop them in the
  background; they continue when the app is opened again.
- Downloads also use mobile data. There is no "Wi-Fi only" setting.
- Token refresh is covered by tests with a fake server, but has not been
  confirmed against the real one.

## Run it

Needs Flutter with Dart 3.13.7 or newer (built with Flutter 3.47.9).

```sh
flutter pub get
flutter run
```

Log in with a student account of the LearnSync API. The API address is in
`lib/core/constants/api_endpoints.dart`.

Release APK, written to `build/app/outputs/flutter-apk/app-release.apk`:

```sh
flutter build apk --release
```

It is signed with the debug key, so it is for testing and not for a store.

After changing the tables in `lib/core/database/tables.dart`:

```sh
dart run build_runner build
```

## Tests

```sh
flutter test
```

The tests use fake data sources and need no internet. The download tests use
real files and a small local server that drops the connection on purpose.

## Structure

The code is grouped by feature, and each feature into `data`, `domain` and
`presentation` where it needs them.

```
lib/
  app/         routes, theme and the login guard
  core/        database, network, errors, storage and shared widgets
  features/
    auth/      login and profile
    courses/   courses, lessons and progress
    downloads/ offline videos
    home/      dashboard and navigation
    player/    video playback
```

The screens read courses from the local database, never directly from the API. A
refresh writes to the database, and the screens follow. A failed refresh
therefore never empties a screen.

Main packages: Riverpod (state), Dio (network), Drift (SQLite), go_router
(navigation), flutter_secure_storage (tokens) and video_player.

Tokens and passwords are not logged. Video addresses contain a token, so
downloads use a separate HTTP client without logging.
