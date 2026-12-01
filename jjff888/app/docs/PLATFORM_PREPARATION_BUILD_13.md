# Native platform preparation — Build 13

After extracting the project, generate the runners and apply the repeatable configuration:

```bash
flutter create --platforms=android,ios,web,windows,linux,macos .
python tooling/prepare_platforms.py --platform all
flutter pub get
```

The script is idempotent. Android changes are limited to the generated application manifest, MainActivity, app Gradle minSdk and the audio notification resources. iOS changes are limited to `Info.plist`, the Podfile and deployment-target entries in the Xcode project.

## Android

- Adds coarse/fine foreground location permission only.
- Adds wake lock and media-playback foreground-service permissions.
- Adds one AudioService service and one media-button receiver (duplicate declarations are consolidated).
- Changes the generated MainActivity to `AudioServiceActivity`.
- Enforces minSdk 23 for the secure-storage plugin.
- Installs the monochrome media notification icon and R8 keep resource.

Do not add background location, an always-on location service or an unrelated foreground service. Review the final merged manifest before publishing.

## iOS

- Adds `NSLocationWhenInUseUsageDescription` in Arabic.
- Adds the `audio` background mode for actual audio playback only.
- Raises deployment target to iOS 15.0 in generated Podfile/Xcode configuration where needed.

The script does not add an always-on location background mode. Review the generated Xcode target capabilities and test the final archive on a real device.

## Other platforms

Web requires the SQLite/WASM setup command and HTTPS for browser location/compass permission. Windows, Linux and macOS do not receive a fabricated compass heading. Desktop and web audio behavior must be verified in their target runtime.
