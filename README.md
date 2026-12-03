# VisionPlay

**Your Videos. Your Streams. One Player.**

VisionPlay is a Flutter video player for videos available through the device's
authorized media library or file picker, and authorized direct HTTPS MP4/HLS
URLs. Local video files remain on the device.

## Features

- Home dashboard with continue watching, recent videos, and favorites.
- Device video discovery with permission-aware access, search, folder and
  favorite filters, sorting, thumbnails, and file import.
- Playback progress, favorites, saved streams, and playlists persisted in a
  local SQLite database.
- Player controls for seeking, playback speed, aspect ratio, fullscreen,
  orientation, lock, horizontal drag and double-tap seeking, and
  volume/brightness gestures.
- A fixed 30-second skip, next-video queue, video details and rename actions,
  favorites, playlist actions, and system sharing.
- Video-frame capture with share support, local-video trimming, and short GIF
  export. Trimmed video clips are added back to the library.
- Android picture-in-picture and audio-only background playback. iOS
  picture-in-picture is not provided by the current playback engine.
- Audio-only playback with Android media notification/lock-screen controls and
  background playback while minimized, when enabled in Settings.
- A selectable player background image and configurable seek interval.
- Language selection for English, Afaan Oromoo, Amharic, Arabic, French,
  Spanish, and Swahili. Navigation and primary settings labels are translated.
- External SRT/WebVTT subtitles and audio/video track selection when supported
  by the platform and stream.
- Direct HTTPS MP4/HLS stream saving and playback.
- Settings for theme, player background, default playback speed, seek interval,
  gestures, background audio, media access, and playback history.

## Run and test

```shell
flutter pub get
flutter run
flutter test
```

The app targets Android and iOS. Device library access depends on platform
permissions; on iOS, users grant access through the Photos permission prompt or
select files through the system picker. Player capabilities such as track
selection and background playback depend on platform and media support. The
operating system stops playback if the user force-stops the app; background
audio is intended for minimizing the app or leaving the player screen open in
the system background.

## Current validation

Widget and queue tests and `flutter analyze` cover the implemented UI and app logic.
Native permission prompts, playback gestures, stream compatibility, and
platform-specific player capabilities still require verification on physical
Android and iOS devices. An Android debug build can be produced with
`flutter build apk --debug`.
