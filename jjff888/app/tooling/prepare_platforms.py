#!/usr/bin/env python3
"""Apply the documented native permissions and audio configuration to Flutter runners.

Run after `flutter create --platforms=... .` and before the first native build.
The operation is idempotent and only modifies the requested generated runner.
"""
from __future__ import annotations

import argparse
import plistlib
import re
import shutil
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ANDROID_NS = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", ANDROID_NS)


def android_attr(name: str) -> str:
    return f"{{{ANDROID_NS}}}{name}"


def _write_xml(path: Path, tree: ET.ElementTree) -> None:
    tree.write(path, encoding="utf-8", xml_declaration=True)


def prepare_android(root: Path) -> list[str]:
    android = root / "android"
    if not android.exists():
        return ["Android runner not present; skipped"]

    manifest = android / "app/src/main/AndroidManifest.xml"
    if not manifest.is_file():
        raise RuntimeError(f"Generated Android manifest not found: {manifest}")

    tree = ET.parse(manifest)
    manifest_root = tree.getroot()
    required_permissions = (
        "android.permission.ACCESS_COARSE_LOCATION",
        "android.permission.ACCESS_FINE_LOCATION",
        "android.permission.WAKE_LOCK",
        "android.permission.FOREGROUND_SERVICE",
        "android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK",
    )
    existing_permissions = {
        node.get(android_attr("name"))
        for node in manifest_root.findall("uses-permission")
    }
    for permission in required_permissions:
        if permission not in existing_permissions:
            ET.SubElement(manifest_root, "uses-permission", {android_attr("name"): permission})

    application = manifest_root.find("application")
    if application is None:
        raise RuntimeError("Android manifest does not contain an <application> element")

    def unique_component(tag: str, name: str) -> ET.Element:
        matches = [
            node for node in application.findall(tag)
            if node.get(android_attr("name")) == name
        ]
        if matches:
            component = matches[0]
            for duplicate in matches[1:]:
                application.remove(duplicate)
            return component
        return ET.SubElement(application, tag, {android_attr("name"): name})

    service = unique_component("service", "com.ryanheise.audioservice.AudioService")
    service.set(android_attr("foregroundServiceType"), "mediaPlayback")
    service.set(android_attr("exported"), "true")
    service.set(android_attr("stopWithTask"), "false")
    service_filters = [
        item for item in service.findall("intent-filter")
        if any(
            action.get(android_attr("name")) == "android.media.browse.MediaBrowserService"
            for action in item.findall("action")
        )
    ]
    if not service_filters:
        intent_filter = ET.SubElement(service, "intent-filter")
        ET.SubElement(intent_filter, "action", {
            android_attr("name"): "android.media.browse.MediaBrowserService"
        })

    receiver = unique_component("receiver", "com.ryanheise.audioservice.MediaButtonReceiver")
    receiver.set(android_attr("exported"), "true")
    receiver_filters = [
        item for item in receiver.findall("intent-filter")
        if any(
            action.get(android_attr("name")) == "android.intent.action.MEDIA_BUTTON"
            for action in item.findall("action")
        )
    ]
    if not receiver_filters:
        intent_filter = ET.SubElement(receiver, "intent-filter")
        ET.SubElement(intent_filter, "action", {
            android_attr("name"): "android.intent.action.MEDIA_BUTTON"
        })
    _write_xml(manifest, tree)

    activity_files = list((android / "app/src/main").rglob("MainActivity.kt"))
    activity_files += list((android / "app/src/main").rglob("MainActivity.java"))
    if len(activity_files) != 1:
        raise RuntimeError(
            f"Expected exactly one generated MainActivity.kt/java, found {len(activity_files)}"
        )
    activity_path = activity_files[0]
    source = activity_path.read_text(encoding="utf-8")
    if activity_path.suffix == ".kt":
        source = source.replace(
            "import io.flutter.embedding.android.FlutterActivity",
            "import com.ryanheise.audioservice.AudioServiceActivity",
        )
        source = re.sub(r"(:\s*)FlutterActivity\s*\(", r"\1AudioServiceActivity(", source)
        if "AudioServiceActivity" not in source:
            raise RuntimeError("Unable to convert Kotlin MainActivity to AudioServiceActivity")
    else:
        source = source.replace(
            "import io.flutter.embedding.android.FlutterActivity;",
            "import com.ryanheise.audioservice.AudioServiceActivity;",
        )
        source = source.replace("extends FlutterActivity", "extends AudioServiceActivity")
        if "AudioServiceActivity" not in source:
            raise RuntimeError("Unable to convert Java MainActivity to AudioServiceActivity")
    activity_path.write_text(source, encoding="utf-8")

    gradle_candidates = [
        android / "app/build.gradle.kts",
        android / "app/build.gradle",
    ]
    gradle_file = next((path for path in gradle_candidates if path.is_file()), None)
    if gradle_file is None:
        raise RuntimeError("Generated Android app Gradle file not found")
    gradle = gradle_file.read_text(encoding="utf-8")
    if gradle_file.suffix == ".kts":
        gradle = re.sub(
            r"minSdk\s*=\s*flutter\.minSdkVersion",
            "minSdk = maxOf(flutter.minSdkVersion, 23)",
            gradle,
        )
        if re.search(r"minSdk\s*=\s*flutter\.minSdkVersion", gradle):
            raise RuntimeError("Could not raise Android minSdk to 23")
    else:
        gradle = re.sub(
            r"minSdkVersion\s+flutter\.minSdkVersion",
            "minSdkVersion 23",
            gradle,
        )
        gradle = re.sub(
            r"minSdk\s*=\s*flutter\.minSdkVersion",
            "minSdk = 23",
            gradle,
        )
        if "flutter.minSdkVersion" in gradle:
            raise RuntimeError("Could not raise Android minSdk to 23")
    gradle_file.write_text(gradle, encoding="utf-8")

    resources = android / "app/src/main/res"
    (resources / "drawable").mkdir(parents=True, exist_ok=True)
    (resources / "raw").mkdir(parents=True, exist_ok=True)
    shutil.copy2(
        root / "docs/platform/android_res/drawable/ic_audio_notification.xml",
        resources / "drawable/ic_audio_notification.xml",
    )
    shutil.copy2(
        root / "docs/platform/android_res/raw/keep.xml",
        resources / "raw/keep.xml",
    )
    return [
        "Android permissions and media service merged",
        "MainActivity switched to AudioServiceActivity",
        "Android minSdk raised to 23",
        "Audio notification resources installed",
    ]


def _bump_ios_deployment_target(text: str) -> str:
    def replace(match: re.Match[str]) -> str:
        value = match.group(1)
        try:
            current = tuple(int(part) for part in value.split("."))
        except ValueError:
            return match.group(0)
        return match.group(0) if current >= (15, 0) else match.group(0).replace(value, "15.0")

    return re.sub(r"IPHONEOS_DEPLOYMENT_TARGET\s*=\s*([0-9]+(?:\.[0-9]+)*)\s*;", replace, text)


def prepare_ios(root: Path) -> list[str]:
    ios = root / "ios"
    if not ios.exists():
        return ["iOS runner not present; skipped"]
    info = ios / "Runner/Info.plist"
    if not info.is_file():
        raise RuntimeError(f"Generated iOS Info.plist not found: {info}")

    with info.open("rb") as stream:
        plist = plistlib.load(stream)
    plist["NSLocationWhenInUseUsageDescription"] = (
        "يستخدم خزائن الهدى موقعك أثناء فتح صفحة مواقيت الصلاة لحساب الأوقات واتجاه القبلة."
    )
    modes = plist.get("UIBackgroundModes", [])
    if not isinstance(modes, list):
        raise RuntimeError("UIBackgroundModes must be an array in the generated Info.plist")
    if "audio" not in modes:
        modes.append("audio")
    plist["UIBackgroundModes"] = modes
    with info.open("wb") as stream:
        plistlib.dump(plist, stream, fmt=plistlib.FMT_XML, sort_keys=False)

    podfile = ios / "Podfile"
    if podfile.is_file():
        text = podfile.read_text(encoding="utf-8")
        if re.search(r"^platform\s+:ios,", text, re.MULTILINE):
            text = re.sub(
                r"^platform\s+:ios,\s*['\"][^'\"]+['\"]",
                "platform :ios, '15.0'",
                text,
                count=1,
                flags=re.MULTILINE,
            )
        else:
            text = "platform :ios, '15.0'\n" + text
        podfile.write_text(text, encoding="utf-8")

    projects = list((ios / "Runner.xcodeproj").rglob("project.pbxproj"))
    if projects:
        for project in projects:
            project.write_text(
                _bump_ios_deployment_target(project.read_text(encoding="utf-8")),
                encoding="utf-8",
            )
    return [
        "iOS When-In-Use location description added",
        "iOS background audio mode enabled",
        "iOS deployment target raised to 15.0 where configured",
    ]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument(
        "--platform", choices=("all", "android", "ios", "web", "windows", "linux", "macos"),
        default="all",
    )
    args = parser.parse_args()
    root = args.root.resolve()
    results: list[str] = []
    try:
        if args.platform in ("all", "android"):
            results.extend(prepare_android(root))
        if args.platform in ("all", "ios"):
            results.extend(prepare_ios(root))
        if args.platform not in ("all", "android", "ios"):
            results.append(f"{args.platform} has no additional native patch in this tool")
    except (OSError, ET.ParseError, plistlib.InvalidFileException, RuntimeError) as exc:
        print(f"Platform preparation failed: {exc}", file=sys.stderr)
        return 1
    for result in results:
        print(f"[OK] {result}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
