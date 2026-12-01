# Android location setup — Build 08

The app requests location only while the user is on the prayer/location screen. Do not add background location permissions for this feature.

In `android/app/src/main/AndroidManifest.xml`, add these permissions as direct children of `<manifest>` (not inside `<application>`):

```xml
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
```

The runtime plugin asks for permission when the user taps **Use device location**. Android 12+ may grant approximate location even if precise permission is present; the app must not describe that result as GPS-precise. `geolocator` documentation currently recommends `compileSdkVersion 35` and requesting coarse/fine together.

No `ACCESS_BACKGROUND_LOCATION` permission, location foreground service, or background mode is required by this build. The `true_compass` package itself does not require a location permission for the magnetometer.

If the platform folders are generated after extraction, merge these manifest entries rather than replacing the manifest wholesale.
