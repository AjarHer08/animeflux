#!/usr/bin/env python3
"""Sesuaikan folder ios/ hasil `flutter create --platforms=ios` agar setara versi Android.

Dipanggil oleh .github/workflows/build-ios.yml (di runner macOS). Aman dijalankan ulang.
"""
import plistlib
import re
import sys
from pathlib import Path

IOS = Path("ios")
BUNDLE_ID = "com.animeflux.id"  # sama dengan applicationId Android


def patch_info_plist():
    p = IOS / "Runner" / "Info.plist"
    with p.open("rb") as f:
        d = plistlib.load(f)
    d["CFBundleDisplayName"] = "AnimeFlux"
    # Sumber video/komik banyak yang http / CDN tak berserti: samakan dengan Android (cleartext boleh).
    d["NSAppTransportSecurity"] = {
        "NSAllowsArbitraryLoads": True,
        "NSAllowsArbitraryLoadsInWebContent": True,
    }
    # Putar audio di latar + unduhan lanjut saat aplikasi ditutup sebentar.
    bg = set(d.get("UIBackgroundModes", []))
    bg.update({"audio", "fetch"})
    d["UIBackgroundModes"] = sorted(bg)
    # File unduhan tampil di app Files (setara folder Download/AnimeFlux di Android).
    d["UIFileSharingEnabled"] = True
    d["LSSupportsOpeningDocumentsInPlace"] = True
    d["NSPhotoLibraryUsageDescription"] = "Dipakai untuk memilih foto profil."
    d["NSCameraUsageDescription"] = "Dipakai untuk mengambil foto profil."
    with p.open("wb") as f:
        plistlib.dump(d, f)
    print("Info.plist ok")


def patch_podfile():
    p = IOS / "Podfile"
    s = p.read_text()
    # Target minimum iOS 13 (dibutuhkan media_kit / inappwebview).
    if re.search(r"^\s*#?\s*platform :ios.*$", s, re.M):
        s = re.sub(r"^\s*#?\s*platform :ios.*$", "platform :ios, '13.0'", s, count=1, flags=re.M)
    else:
        s = "platform :ios, '13.0'\n" + s
    # permission_handler: aktifkan izin notifikasi (dipakai flutter_downloader).
    marker = "flutter_additional_ios_build_settings(target)"
    inject = (
        "\n    target.build_configurations.each do |config|\n"
        "      config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= ['$(inherited)']\n"
        "      config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] << 'PERMISSION_NOTIFICATIONS=1'\n"
        "      config.build_settings['CODE_SIGNING_ALLOWED'] = 'NO'\n"
        "      config.build_settings['CODE_SIGNING_REQUIRED'] = 'NO'\n"
        "      config.build_settings['CODE_SIGN_IDENTITY'] = ''\n"
        "      config.build_settings['EXPANDED_CODE_SIGN_IDENTITY'] = ''\n"
        "    end\n"
    )
    if "PERMISSION_NOTIFICATIONS" not in s:
        if marker not in s:
            sys.exit("Podfile: baris flutter_additional_ios_build_settings tidak ditemukan")
        s = s.replace(marker, marker + inject, 1)
    p.write_text(s)
    print("Podfile ok")


def patch_pbxproj():
    p = IOS / "Runner.xcodeproj" / "project.pbxproj"
    s = p.read_text()
    s = re.sub(r"PRODUCT_BUNDLE_IDENTIFIER = com\.animeflux\.animeflux;", f"PRODUCT_BUNDLE_IDENTIFIER = {BUNDLE_ID};", s)
    s = re.sub(r"IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;", "IPHONEOS_DEPLOYMENT_TARGET = 13.0;", s)
    p.write_text(s)
    if BUNDLE_ID not in s:
        print("PERINGATAN: bundle id tidak terganti (nama proyek berbeda?)")
    print("project.pbxproj ok")


def patch_app_delegate():
    p = IOS / "Runner" / "AppDelegate.swift"
    s = p.read_text()
    print("---- AppDelegate.swift (asli) ----")
    print(s)
    print("----------------------------------")
    if "FlutterDownloaderPlugin" in s:
        return
    m = re.search(r"^([ \t]*)return super\.application\(application, didFinishLaunchingWithOptions: launchOptions\)",
                  s, re.M)
    if not m or "import Flutter" not in s:
        print("PERINGATAN: AppDelegate tidak dikenali; callback flutter_downloader dilewati")
        return
    indent = m.group(1)
    call = f"{indent}FlutterDownloaderPlugin.setPluginRegistrantCallback(registerDownloaderPlugin)\n"
    s = s[: m.start()] + call + s[m.start():]
    s = s.replace("import Flutter\n", "import Flutter\nimport flutter_downloader\n", 1)
    s += (
        "\nfunc registerDownloaderPlugin(registry: FlutterPluginRegistry) {\n"
        "  if !registry.hasPlugin(\"FlutterDownloaderPlugin\") {\n"
        "    FlutterDownloaderPlugin.register(with: registry.registrar(forPlugin: \"FlutterDownloaderPlugin\")!)\n"
        "  }\n"
        "}\n"
    )
    p.write_text(s)
    print("AppDelegate ok")


if __name__ == "__main__":
    if not IOS.is_dir():
        sys.exit("Folder ios/ tidak ada — jalankan `flutter create --platforms=ios` dulu")
    patch_info_plist()
    patch_podfile()
    patch_pbxproj()
    patch_app_delegate()
