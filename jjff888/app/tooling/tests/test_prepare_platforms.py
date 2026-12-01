from __future__ import annotations

import plistlib
import tempfile
import unittest
from pathlib import Path

from tooling.prepare_platforms import prepare_android, prepare_ios


class PlatformPreparationTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        (self.root / "docs/platform/android_res/drawable").mkdir(parents=True)
        (self.root / "docs/platform/android_res/raw").mkdir(parents=True)
        (self.root / "docs/platform/android_res/drawable/ic_audio_notification.xml").write_text(
            '<vector xmlns:android="http://schemas.android.com/apk/res/android" />',
            encoding="utf-8",
        )
        (self.root / "docs/platform/android_res/raw/keep.xml").write_text(
            '<resources xmlns:tools="http://schemas.android.com/tools" />', encoding="utf-8"
        )

    def tearDown(self) -> None:
        self.temp.cleanup()

    def test_android_preparation_is_idempotent(self) -> None:
        base = self.root / "android/app/src/main"
        (base / "kotlin/org/example/app").mkdir(parents=True)
        (base / "res/drawable").mkdir(parents=True)
        (base / "res/raw").mkdir(parents=True)
        (base / "AndroidManifest.xml").write_text(
            '''<manifest xmlns:android="http://schemas.android.com/apk/res/android">
              <application android:label="test">
                <activity android:name=".MainActivity" />
              </application>
            </manifest>''', encoding="utf-8"
        )
        (base / "kotlin/org/example/app/MainActivity.kt").write_text(
            "package org.example.app\nimport io.flutter.embedding.android.FlutterActivity\n"
            "class MainActivity : FlutterActivity()\n", encoding="utf-8"
        )
        gradle = self.root / "android/app/build.gradle.kts"
        gradle.parent.mkdir(parents=True, exist_ok=True)
        gradle.write_text("defaultConfig { minSdk = flutter.minSdkVersion }", encoding="utf-8")

        prepare_android(self.root)
        prepare_android(self.root)

        import xml.etree.ElementTree as ET
        manifest = ET.parse(base / "AndroidManifest.xml").getroot()
        android = "{http://schemas.android.com/apk/res/android}"
        permissions = [node.get(android + "name") for node in manifest.findall("uses-permission")]
        self.assertEqual(len(permissions), len(set(permissions)))
        self.assertIn("android.permission.ACCESS_FINE_LOCATION", permissions)
        app = manifest.find("application")
        self.assertEqual(len(app.findall("service")), 1)
        self.assertEqual(len(app.findall("receiver")), 1)
        self.assertIn("AudioServiceActivity", (base / "kotlin/org/example/app/MainActivity.kt").read_text())
        self.assertIn("maxOf(flutter.minSdkVersion, 23)", gradle.read_text())
        self.assertTrue((base / "res/drawable/ic_audio_notification.xml").is_file())
        self.assertTrue((base / "res/raw/keep.xml").is_file())

    def test_ios_configuration_sets_only_foreground_location_and_audio_mode(self) -> None:
        runner = self.root / "ios/Runner"
        runner.mkdir(parents=True)
        info = runner / "Info.plist"
        with info.open("wb") as stream:
            plistlib.dump({"CFBundleName": "test"}, stream)
        podfile = self.root / "ios/Podfile"
        podfile.write_text("platform :ios, '13.0'\n", encoding="utf-8")
        project = self.root / "ios/Runner.xcodeproj/project.pbxproj"
        project.parent.mkdir(parents=True)
        project.write_text("IPHONEOS_DEPLOYMENT_TARGET = 13.0;\n", encoding="utf-8")

        prepare_ios(self.root)
        prepare_ios(self.root)

        with info.open("rb") as stream:
            plist = plistlib.load(stream)
        self.assertIn("NSLocationWhenInUseUsageDescription", plist)
        self.assertEqual(plist["UIBackgroundModes"], ["audio"])
        self.assertNotIn("location", plist["UIBackgroundModes"])
        self.assertIn("platform :ios, '15.0'", podfile.read_text())
        self.assertIn("IPHONEOS_DEPLOYMENT_TARGET = 15.0;", project.read_text())

    def test_missing_platforms_are_skipped_without_failure(self) -> None:
        self.assertIn("not present", prepare_android(self.root)[0])
        self.assertIn("not present", prepare_ios(self.root)[0])


if __name__ == "__main__":
    unittest.main()
