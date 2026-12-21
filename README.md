# MacKVM — Control an iPhone or iPad with Mac AirPlay and a trackpad

[中文说明](README.zh-CN.md) · [macOS checks](https://github.com/chenshaorong0118/mac-iphone-ipad-kvm/actions/workflows/check.yml) · [ESP32-S3 firmware](firmware/ihidcore_hub/ihidcore_hub.ino)

MacKVM adds a transparent input window over Apple's **AirPlay Receiver** on macOS. The Mac displays the original mirror. A Swift AppKit overlay maps clicks, drags and up to five independent trackpad contacts to an ESP32-S3 connected over USB. The board sends Bluetooth LE HID touch and keyboard reports to the iPhone or iPad.

MacKVM does not capture screen pixels, decode video, start a web server or require a model API key. You need a board for device input. You can try the overlay without one.

**Experimental.** Target a Mac with the windowed AirPlay Receiver reported in [macOS 27.3 RC](https://pdfu.dev/airplay-receiver-app). See [Apple's AirPlay setup](https://support.apple.com/en-mt/guide/mac-help/mchld7e543a0/mac). The older full-screen receiver and Apple's separate iPhone Mirroring app are unsupported. Live AirPlay, physical multi-touch and Skydive interaction need hardware testing.

## Try the native overlay

Install Xcode Command Line Tools with `xcode-select --install` if needed. The launcher builds locally with Swift and Clang.

```bash
git clone https://github.com/chenshaorong0118/mac-iphone-ipad-kvm.git
cd mac-iphone-ipad-kvm
bash start.command --demo
```

| Command | What it does |
| --- | --- |
| `bash start.command --demo` | Opens a synthetic target window. No serial connection. |
| `bash start.command` | Previews the overlay on your actual AirPlay window. No device input. |
| `bash start.command --serial /dev/cu.usbmodemXXXX` | Opens a board. Input stays off until explicitly enabled. |

1. Enable AirPlay Receiver on your Mac. On the phone or tablet choose Control Center → Screen Mirroring → your Mac. Switch to windowed viewing.
2. Keep one receiver window fully visible on one display. Place the MacKVM panel beside it. Start with preview mode and choose the device orientation.
3. Click **两点校准** (calibrate). Click the top left and bottom right of the actual image with the mouse to exclude bars and window chrome. The default covers the entire window.
4. Click **启用控制** (enable). Check that the green outline matches the image. Mouse mode accepts clicks and drags. Option-drag creates two symmetric contacts for zoom and rotation.
5. For **触控板** (trackpad), move the pointer over the overlay, lift your hand, then place your fingers down. Absolute trackpad positions map to the image. macOS can intercept system gestures.
6. **Esc** hides the overlay and requests release. Stop before intentionally moving or resizing the mirror. Recalibrate after resizing, changing devices or rotating. The panel also has Home, Back, Backspace, Return and single-line Unicode input.

## Connect hardware

If your board already runs the MacKVM firmware with streaming `mt` support, keep it. The older Hub firmware lacks this command. Check your board layout and back up before flashing. The example compiles for a 4 MB ESP32-S3 using Arduino ESP32 3.3.12 and NimBLE-Arduino.

```bash
arduino-cli compile --fqbn esp32:esp32:esp32s3:USBMode=hwcdc,FlashSize=4M,PSRAM=disabled,PartitionScheme=huge_app firmware/ihidcore_hub
ls /dev/cu.usb*
```

Following the original project setup, enable Accessibility → Zoom at 1×, disable AssistiveTouch and pair **iHIDCore-Hub** on the target device. Attach the board to the Mac by USB. Quit preview and use the serial command above with your own path. Test corners, rotation and lifting one finger early on a blank drawing.

## What can stop input?

MacKVM checks window identity and geometry, including overlap by ordinary windows. Losing focus, losing the target or overflowing the input queue stops control. **Verify that the mirrored device is also the paired device.** Geometry cannot reveal frozen video, a same-window source switch or every floating panel. Use supervised sessions only. Esc cannot recall a command already sent. The board releases streaming touches after roughly 500 ms without updates. Restart after a serial fault.

Computer-use agents such as Skydive can try mouse mode. Window targeting and focus are unverified. Independent contacts come from the physical trackpad. The [previous Web KVM](https://github.com/chenshaorong0118/mac-iphone-ipad-kvm/tree/e6ecf1a769a6a861a40f206222f90f67875b515a) remains available in Git history.

## Verification and source

The [macOS workflow](.github/workflows/check.yml) builds the app, tests coordinate mapping, finger IDs and queue behavior, exercises tagged serial replies with a pseudo-terminal and runs a synthetic AppKit window test. It does not pair devices.

Derived from [apple-hid-agent](https://github.com/chenshaorong0118/apple-hid-agent/tree/46b12e650a789ccecb799ad2d9f815b2070578d3). [AGPL-3.0-or-later](LICENSE).
