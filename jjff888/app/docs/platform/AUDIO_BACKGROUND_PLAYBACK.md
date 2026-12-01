# Native Audio Setup — Build 09

The ZIP does not include generated `android/`, `ios/`, `windows/`, `linux/` or `macos/` runner folders. Generate them first, then apply the relevant settings.

```bash
flutter create --platforms=android,ios,web,windows,macos,linux .
flutter pub get
```

## Android

In `android/app/src/main/AndroidManifest.xml`, add the permissions above the `<application>` element:

```xml
<uses-permission android:name="android.permission.WAKE_LOCK" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK" />
```

For Android 14+ media playback foreground services, keep the media-playback foreground-service permission and service type. Inside `<application>`, use the service/receiver declarations from the `audio_service` 0.18.19 setup guide:

```xml
<service
    android:name="com.ryanheise.audioservice.AudioService"
    android:foregroundServiceType="mediaPlayback"
    android:exported="true"
    android:stopWithTask="false">
    <intent-filter>
        <action android:name="android.media.browse.MediaBrowserService" />
    </intent-filter>
</service>

<receiver
    android:name="com.ryanheise.audioservice.MediaButtonReceiver"
    android:exported="true">
    <intent-filter>
        <action android:name="android.intent.action.MEDIA_BUTTON" />
    </intent-filter>
</receiver>
```

Set the app's launcher activity to extend `AudioServiceActivity` (or follow the matching `AudioServiceFragmentActivity` integration if the app uses fragments). Do not add a second duplicate audio service or receiver. Merge these snippets with the generated manifest rather than replacing the entire file.

Copy `docs/platform/android_res/drawable/ic_audio_notification.xml` to `android/app/src/main/res/drawable/ic_audio_notification.xml`. Copy `docs/platform/android_res/raw/keep.xml` to `android/app/src/main/res/raw/keep.xml` so R8 does not strip the custom notification drawable. The Dart `AudioServiceConfig` points to `drawable/ic_audio_notification`; this is a monochrome transparent status icon, not the full-colour launcher image.

Android notification permission behavior depends on the target Android version and the application's notification UX. Request `POST_NOTIFICATIONS` at runtime only if your notification policy requires it; do not treat it as a substitute for the foreground-service permissions above.

## iOS

In `ios/Runner/Info.plist`, merge:

```xml
<key>UIBackgroundModes</key>
<array>
    <string>audio</string>
</array>
```

Also enable **Background Modes → Audio, AirPlay, and Picture in Picture** in the Xcode target capabilities. The audio background mode is for actual audio playback; it is not a general-purpose background execution entitlement.

## macOS

Confirm the deployment target meets the current `audio_service` package requirement and test lock-screen/control-center behavior on a real Mac. If CocoaPods is used, regenerate/install pods after changing package dependencies.

## Windows

`just_audio_media_kit` is initialized in `main.dart`, with `media_kit_libs_windows_audio` included. Test both Debug and Release. This build provides in-app playback controls; do not advertise Android-style lock-screen notifications on Windows.

## Linux

`just_audio_media_kit` and `media_kit_libs_linux` provide playback. `audio_service_mpris` exposes media-session integration on desktop environments that implement MPRIS. MPRIS 0.2.1 supports common playback and position controls but does not expose shuffle or loop-state controls externally. Test a supported desktop session; availability is environment-dependent. No GNOME/KDE media controls should be assumed without a device test.

## Web

Run `dart run sqflite_common_ffi_web:setup` for SQLite assets. Audio providers must send the required CORS headers for the deployed app origin. Browser autoplay restrictions require a user gesture before playback. Browser streaming is supported; the app's persistent-download feature is intentionally disabled on web in Build 09.
