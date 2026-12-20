# AURACUT

A video editor for Android, built with Flutter (UI), Kotlin (native export) and
Android Media3 Transformer (video processing).

Design: black `#080808`, charcoal panels, cinematic red `#FF2020`.

## Getting the app

The APK is built by GitHub Actions on every push.

1. Open the repository on GitHub, then **Actions**.
2. Open the newest green run.
3. Under **Artifacts** download:
   - `auracut-debug-apk` - for testing. **All premium features are unlocked**
     in this build (owner build).
   - `auracut-release-apk` - the release build. Premium stays locked until
     billing exists. It is signed with the debug key unless you add the
     signing secrets (see below), so it is not for the Play Store yet.
4. Unzip, copy the `.apk` to your phone, open it and allow "Install unknown apps".

Android 7.0 (API 24) or newer.

## What works

- Home: recent projects, drafts, tips, settings, premium screen.
- Projects: create, rename, delete, reopen, automatic saving.
- Import: videos through the system photo picker (no storage permission),
  audio from the file picker, duration and resolution shown, preview, remove.
- Editor: video preview, play/pause, seek bar, full screen, timeline with zoom,
  select, drag to reorder, split, trim, delete, undo/redo.
- Video: crop (presets), rotate, flip, brightness, contrast, saturation,
  exposure, speed 0.25x to 4x (slow and fast motion), filters.
- Filters: Black & White, Warm, Cool (free); Cinematic, Dark, Vintage,
  High Contrast (premium).
- Audio: music from your files, volume, fade in/out, trim, split, extract the
  soundtrack from a video.
- Text: font, colour, size, shadow, outline, background, position, start and
  duration, animations (fade, pop, slide, typewriter).
- Export: 720p / 1080p / 4K (only when the footage supports it), 24 / 30 /
  60 FPS (60 only for 60 FPS footage), progress, cancel, error messages, saved
  to `Movies/AURACUT` in the gallery. Video is streamed, never fully loaded
  into memory.
- Premium: architecture and screen only. Billing is disabled.

## Not finished

- **Transitions** (fade, dissolve, zoom, slide, blur) are not implemented yet
  and are not shown in the app.
- Typewriter text is exported as a fade.
- Preview quality selection (the player cannot change decoding quality).
- No bundled music or sound effects (licensing): you import your own.
- Real subscriptions: needs a Google Play Console account and Google Play
  Billing; `lib/core/premium.dart` is the single place to connect it.
- Audio waveform and video thumbnails on the timeline.
- Text cannot be dragged directly on the preview; use the position sliders.
- Sound effects/music are not mixed with loudness normalisation.

## Project layout

```
lib/
  core/        models (timeline, look, project), colour pipeline, premium rules
  data/        project storage and state
  features/    home, editor, export, library, premium, settings
native_overlay/  Kotlin (export engine, audio fade, audio extraction)
tool/            scripts that prepare the generated Android project
.github/workflows/android.yml   build, test, APKs
```

The `android/` folder is generated in CI by `flutter create`, then
`native_overlay/` is copied on top and `tool/patch_android.sh` adds the Media3
dependencies and release signing. This keeps it matching the Flutter version.

## Building on your own computer

```
flutter create --platforms=android --org com.auracut --project-name auracut .
cp -R native_overlay/. .
bash tool/patch_android.sh
flutter pub get
flutter test
flutter build apk --debug      # or --release
```

## Release signing (Play Store)

Create a keystore once and keep it safe (losing it means you cannot update the
app). In GitHub: **Settings > Secrets and variables > Actions**, add
`KEYSTORE_BASE64` (the .jks file, base64), `KEYSTORE_PASSWORD`, `KEY_ALIAS`,
`KEY_PASSWORD`. The next build produces a properly signed release APK.

## Future updates

- Update Flutter: change `flutter-version` in `.github/workflows/android.yml`.
- Update Media3: change `MEDIA3_VERSION` in `tool/patch_android.sh`. Media3
  effects are marked unstable and their API changes between versions; if the
  build fails, the workflow prints the real class signatures.
- Billing: implement the purchase check behind `Entitlements.hasSubscription`.
- Version number: `pubspec.yaml` (`version: 0.1.0+1`).
