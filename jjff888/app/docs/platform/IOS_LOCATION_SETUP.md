# iOS location setup — Build 08

Add a meaningful location-use explanation to `ios/Runner/Info.plist`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>يستخدم خزائن الهدى موقعك أثناء فتح صفحة مواقيت الصلاة لحساب الأوقات واتجاه القبلة.</string>
```

The app requests location only while in use. Do not enable the Location Updates background mode or request always-on location permission for this feature. The compass heading itself does not request GPS; the app separately uses the saved location to compute true-north declination and the Qibla bearing.

Set the iOS deployment target to **15.0 or newer** for the live compass implementation. Test the final deployment target and both CocoaPods/Swift Package Manager integration paths using the actual Xcode project generated for release.
