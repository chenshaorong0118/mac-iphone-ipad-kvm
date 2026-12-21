# MacKVM — Control an iPhone or iPad from a Mac

[中文说明](README.zh-CN.md) · [macOS build](https://github.com/chenshaorong0118/mac-iphone-ipad-kvm/actions/workflows/check.yml) · [Firmware source](firmware/ihidcore_hub/ihidcore_hub.ino)

MacKVM is an experimental **Web KVM for iPhone and iPad on macOS**. It receives an AirPlay screen mirror and sends touch and keyboard input through an ESP32-S3 Bluetooth LE HID device. The Mac window maps individual trackpad contacts to the mirrored screen. No iOS app, jailbreak, cloud account or model API key is required by MacKVM.

**Status** · Firmware compilation and offline browser tests passed. Physical iPhone, iPad, Mac trackpad and Skydive sessions still need testing. [What the tests cover](#verification).

## How does MacKVM control iOS and iPadOS?

| Path | Implementation |
| --- | --- |
| Video | iPhone or iPad → AirPlay → UxPlay → in-memory JPEG → local web canvas |
| Native multi-touch | Mac trackpad → AppKit NSTouch → WKWebView → up to five contact IDs |
| Browser control | Click, hold, drag, or Option-drag for a symmetric pinch or rotation |
| Device input | Local Python server → USB serial → ESP32-S3 → BLE HID digitizer, keyboard and Unicode |

AirPlay carries the picture. **Real device control needs the ESP32-S3** running the included firmware. Each touch snapshot carries independent positions. When one finger lifts, the remaining fingers keep their IDs. See [Mac capture](main.swift), [browser events](app.js) and [serial bridge](kvm.py).

## Try the Mac trackpad demo without hardware

Install Python 3.10+ and Xcode Command Line Tools on a Mac.

```bash
git clone https://github.com/chenshaorong0118/mac-iphone-ipad-kvm.git
cd mac-iphone-ipad-kvm
bash start.command
```

The default demo stays offline. Click **启用原生触控板** (enable trackpad), move the pointer over the target, lift your hand, then place two fingers down. Rotate them and lift one at a time. Press Esc to release all contacts. macOS may intercept system gestures. The interface currently uses Chinese labels.

## Connect an iPhone or iPad

1. Install [UxPlay for macOS](https://github.com/FDH2/UxPlay#readme) with GStreamer, libav, jpegenc and fdsink. Make sure the terminal can run `uxplay`.
2. Use an ESP32-S3 with USB CDC. Back up the board, check its flash layout and install the [included Arduino sketch](firmware/ihidcore_hub/ihidcore_hub.ino). Earlier Hub firmware lacks the streaming `mt` command. The reference build uses Arduino ESP32 3.3.12 and NimBLE-Arduino. For a matching 4 MB board, compile with the command below.
3. On iOS or iPadOS, follow the original project's setup. Enable Accessibility → Zoom at 1×, turn off AssistiveTouch and pair **iHIDCore-Hub** over Bluetooth. Connect the board to your Mac using a USB data cable.
4. Replace the serial device path below with your own.

```bash
arduino-cli compile --fqbn esp32:esp32:esp32s3:USBMode=hwcdc,FlashSize=4M,PSRAM=disabled,PartitionScheme=huge_app firmware/ihidcore_hub
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
ls /dev/cu.usb*
bash start.command --serial /dev/cu.usbmodemXXXX
```

Select **Control Center → Screen Mirroring → MacKVM**. Choose the matching orientation in the sidebar. Check all four corners in a blank drawing before interacting with other apps. Use one controller and one paired device at a time. Check that the mirrored and paired devices match.

## Can Skydive operate the Web KVM?

The local page exposes a screen canvas, text field, Home, Back and keyboard buttons for a computer-use agent such as Skydive. For a browser-only session, run `.venv/bin/python kvm.py --serial /dev/cu.usbmodemXXXX` and open **http://127.0.0.1:18765/**. Use either the browser or the native window. Independent trackpad contacts require the native window. There is no private Skydive integration or verified agent-generated five-finger input.

## Privacy and limits

The web server binds to loopback. UxPlay advertises on your local network. Use a trusted network. The bridge processes mirrored frames in memory and does not capture your Mac desktop. Frames older than one second block new inputs. The firmware releases streaming touches after approximately 500 ms without updates. Esc clears pending actions but cannot retract a sent key or interrupt text already being typed.

## Verification

- `python3 -m unittest -v` checks frame parsing, validation, request restrictions and tagged serial commands.
- [Browser demo test](test_web.cjs) checks injected finger IDs, partial release and Esc. [Synthetic stream test](test_stream.cjs) checks landscape mapping and stale-frame release. These ran on Windows with Edge and a mock serial port.
- The ESP32-S3 sketch compiled locally. Hardware acceptance still needs live AirPlay, orientation changes, concurrent contacts, reconnects and Unicode typing.

Derived from [apple-hid-agent at 46b12e6](https://github.com/chenshaorong0118/apple-hid-agent/tree/46b12e650a789ccecb799ad2d9f815b2070578d3). Licensed under [AGPL-3.0-or-later](LICENSE).
