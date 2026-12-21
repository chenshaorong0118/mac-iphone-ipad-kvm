# Skydive for iPhone & iPad — Native Mac Multi-Touch Control

**MacKVM** is an independent macOS project for controlling an iPhone or iPad from a Mac. Apple’s AirPlay Receiver displays the screen. A transparent overlay maps mouse and trackpad input to Bluetooth HID touch reports sent by an ESP32-S3.

[简体中文](README.zh-CN.md) · [Setup & troubleshooting](docs/guide.md) · [Firmware](firmware/ihidcore_hub/ihidcore_hub.ino) · [macOS tests](https://github.com/chenshaorong0118/skydive-iphone-ipad/actions/workflows/check.yml)

```text
                     screen mirroring
 iPhone / iPad ───────── AirPlay ──────────▶ Mac
       ▲                                      │
       │                              mouse or trackpad
       │                                      │
       └──── Bluetooth HID ──── ESP32-S3 ◀── USB
```

**Experimental.** The Mac app builds and runs against a simulated window in CI. Live AirPlay, physical multi-touch and Skydive control still need device testing.

## Try it without a phone or board

On a Mac with Xcode Command Line Tools, run

```bash
git clone https://github.com/chenshaorong0118/skydive-iphone-ipad.git
cd skydive-iphone-ipad
bash start.command --demo
```

Move the control panel beside the dark demo window. Click **启用控制** (Enable), hold **Option** and drag inside the green outline. Two dots should move around the center. Release the mouse, then press **Esc** to hide the overlay.

The panel uses Chinese labels. [See the control translations and gestures](docs/guide.md#controls).

## What do I need?

| Goal | Requirements | Start from the project folder |
| --- | --- | --- |
| Try gestures | Mac and Xcode Command Line Tools | `bash start.command --demo` |
| Check the fit over a real mirror | A Mac with the windowed AirPlay Receiver and an iPhone or iPad | `bash start.command` |
| Send input to the device | The above plus a USB-connected ESP32-S3 running [MacKVM firmware](firmware/ihidcore_hub/ihidcore_hub.ino), paired with that device | `bash start.command --serial /dev/cu.usbmodemXXXX` |

Replace the example port with the one on your Mac. **Preview never sends input.** When you restart in serial mode, calibrate again before enabling control. [Connect your first device →](docs/guide.md#connect-a-device)

## What can I do?

- **Mouse** — click, hold or drag. Option-drag simulates a symmetric two-finger pinch or rotation.
- **Trackpad** — map up to five individual finger positions to the image. One finger can stay down while another lifts. macOS may intercept system gestures.
- **Keyboard** — send a line of Unicode text or use Home, Back, Backspace and Return.

## How would Skydive control an iPhone or iPad?

Skydive can try the same mouse interface you use. Start MacKVM in preview mode, align the green outline with the mirrored image, then select **鼠标 / Skydive** and enable control. Ask the agent to click a point inside the outline. In preview, look for a dot on the Mac. No input reaches the device until you restart in [serial mode](docs/guide.md#connect-a-device), recalibrate and enable control.

This is an unofficial experiment. MacKVM exposes no Skydive-specific API. Switching focus pauses control, and individual trackpad contacts require a physical trackpad.

## Where do the pixels go?

The Mac displays the picture directly. MacKVM reads window geometry and does not capture, re-encode or serve the screen. The app uses Swift, AppKit and a C serial driver. It needs no separate receiver, browser, Python runtime or iOS companion app.

This also means **MacKVM cannot see a frozen picture or confirm which device is on screen**. Verify that the AirPlay source and Bluetooth target match. Keep the session supervised. [Safety and recovery](docs/guide.md#recovery)

## Project links

[Native window](main.swift) · [Touch handling](Surface.swift) · [Serial transport](Serial.c) · [Test coverage](docs/guide.md#verification) · [Previous Web KVM](https://github.com/chenshaorong0118/skydive-iphone-ipad/tree/e6ecf1a769a6a861a40f206222f90f67875b515a)

Derived from [apple-hid-agent](https://github.com/chenshaorong0118/apple-hid-agent/tree/46b12e650a789ccecb799ad2d9f815b2070578d3). Licensed under [AGPL-3.0-or-later](LICENSE).
