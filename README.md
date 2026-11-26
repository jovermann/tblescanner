# BLE Scanner

A macOS 13+ SwiftUI scanner for Bluetooth Low Energy advertisements. It keeps scanning with duplicate discovery enabled, counts every callback, and refreshes the device table at most once every 200 ms. The table includes connectability and manufacturer bytes. Click a column heading to sort in either direction. Devices with the most received advertisements appear first initially. Select a device to see its latest advertising fields in alphabetical order and scan details.

CoreBluetooth on macOS does not expose peripheral MAC addresses. The Identifier column shows its UUID instead, and the detail view states this explicitly.

## Build and run

```sh
make
open -a "$PWD/BLEScanner.app"
```

`make` builds the release executable and creates `BLEScanner.app` in this directory. Open the app with the command above or double-click it in Finder. If it is already running behind other windows, use `open -a "$PWD/BLEScanner.app"` again to bring it forward. Run `make test` for the test suite and `make clean` to remove the app bundle and SwiftPM build output. `make -n clean` previews the cleanup command.

The bundled app includes the Bluetooth usage description required for the macOS permission prompt. Allow Bluetooth access when prompted. **Pause**, **Resume**, and **Clear** are available above the table.

## Headless mode

Run the executable inside the bundle to retain the same Bluetooth permission identity:

```sh
BLEScanner.app/Contents/MacOS/BLEScanner --headless --duration 10 --verbose
BLEScanner.app/Contents/MacOS/BLEScanner --headless --count 100 --json
```

`--duration` limits runtime and defaults to 10 seconds; `--count` exits early after the requested number of callbacks. `--sort` accepts `name`, `identifier`, `rssi`, `last-seen`, `received`, `connectable`, or `manufacturer`. `--ascending` reverses the default descending order. `--json` prints each frame as a JSON line, followed by a JSON summary containing the sorted devices. `--demo` supplies repeatable sample frames for hardware independent testing, for example `--headless --demo --count 5 --json`. Use `--help` for all options.

The tests cover frame aggregation, both directions of every sort column, details, advertising data conversion, update throttling, CLI validation, and a deterministic headless run. Live radio reception and the system Bluetooth permission prompt require a Mac with Bluetooth hardware.

License: [Boost Software License 1.0](LICENSE).
