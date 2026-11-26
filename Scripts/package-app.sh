#!/bin/bash
# Copyright (c) 2026 Johannes Overmann. Licensed under the Boost Software License 1.0.
set -euo pipefail

dry_run=0
verbose=0
for argument in "$@"; do
    case "$argument" in
        --dry-run) dry_run=1 ;;
        -v|--verbose) verbose=1 ;;
        -h|--help)
            cat <<'EOF'
Build a macOS BLEScanner.app bundle with Bluetooth permission metadata.

Usage: Scripts/package-app.sh [--dry-run] [-v|--verbose]

  --dry-run   Print the planned actions without writing files
  -v         Print individual operations

BLEScanner version 0.0.1 (2026-11-20)
Copyright (c) 2026 Johannes Overmann. BSL-1.0.
https://github.com/jovermann/tblescanner
EOF
            exit 0
            ;;
        *) echo "Unknown option: $argument" >&2; exit 2 ;;
    esac
done

root_dir="$(cd "$(dirname "$0")/.." && pwd)"
app_dir="$root_dir/BLEScanner.app"
binary_path="$root_dir/.build/release/BLEScanner"
if (( dry_run )); then
    echo "Would run: swift build -c release"
    echo "Would create: $app_dir/Contents/MacOS"
    echo "Would copy: $binary_path to $app_dir/Contents/MacOS/BLEScanner"
    echo "Would write: $app_dir/Contents/Info.plist"
    exit 0
fi
if (( verbose )); then echo 'Building release executable'; fi
cd "$root_dir"
swift build -c release
if (( verbose )); then echo "Creating $app_dir"; fi
mkdir -p "$app_dir/Contents/MacOS"
cp "$binary_path" "$app_dir/Contents/MacOS/BLEScanner"
cat > "$app_dir/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
    <key>CFBundleName</key><string>BLE Scanner</string>
    <key>CFBundleDisplayName</key><string>BLE Scanner</string>
    <key>CFBundleIdentifier</key><string>de.jovermann.BLEScanner</string>
    <key>CFBundleExecutable</key><string>BLEScanner</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.0.1</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>NSBluetoothAlwaysUsageDescription</key><string>Scan for nearby Bluetooth Low Energy devices and display their advertising data.</string>
    <key>NSHighResolutionCapable</key><true/>
</dict></plist>
EOF
if (( verbose )); then echo "Built $app_dir"; fi
