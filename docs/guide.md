# MacKVM setup and troubleshooting

[Back to the README](../README.md) · [简体中文](guide.zh-CN.md)

## Check the Mac first

1. Run `xcode-select -p` in Terminal. If the developer tools are missing, run `xcode-select --install` and finish installation. The launcher compiles the app on each start.
2. Turn on AirPlay Receiver in Mac System Settings. On the iPhone or iPad, open Control Center → Screen Mirroring and choose the Mac. [Apple’s instructions](https://support.apple.com/en-mt/guide/mac-help/mchld7e543a0/mac)
3. **Check that the mirror can switch to a window.** MacKVM targets the [standalone receiver reported in macOS 27.3 RC](https://pdfu.dev/airplay-receiver-app). It matches the application path `/System/Library/CoreServices/AirPlay Receiver.app`. The older full-screen receiver, Apple’s separate iPhone Mirroring app and third-party receivers are outside this match.

Run `bash start.command` in the project folder. This opens a preview even if a board is plugged in. Follow [Calibration](#calibration) and check the green outline before buying or configuring hardware. If the window is missing, see [Recovery](#recovery).

## Connect a device

### Firmware

If your ESP32-S3 already has MacKVM firmware with the streaming `mt` command, continue to pairing. The original Hub firmware lacks this command. Use an ESP32-S3 with USB CDC.

The [sketch](../firmware/ihidcore_hub/ihidcore_hub.ino) uses Arduino ESP32 and NimBLE-Arduino. The reference build used ESP32 core 3.3.12. This command only compiles the example for a 4 MB configuration.

```bash
arduino-cli compile --fqbn esp32:esp32:esp32s3:USBMode=hwcdc,FlashSize=4M,PSRAM=disabled,PartitionScheme=huge_app firmware/ihidcore_hub
```

For a first install, back up the board and check its model, flash size, partition scheme and USB mode before uploading the sketch with Arduino IDE or CLI. Launching the Mac app does not flash the board.

### Pairing and serial port

Use the original project’s settings on the phone or tablet. Enable Accessibility → Zoom at 1×, turn off AssistiveTouch and pair **iHIDCore-Hub** in Bluetooth settings.

Connect the board to the Mac with a USB data cable. Compare the output of `ls /dev/cu.*` before and after connecting it. Quit preview and close any serial monitor using the new port. Replace the example path with yours.

```bash
bash start.command --serial /dev/cu.usbmodemXXXX
```

The title should read **MacKVM · USB HID**. This confirms that the port opened. Check the Bluetooth connection on the device and verify that it is the one being mirrored.

### Calibration

1. Keep a single mirror fully visible on one display. Move the panel beside it. Select the orientation. The menu lists portrait, landscape right, landscape left and upside-down portrait in that order.
2. Press Esc if control is active. Click **两点校准** (Calibrate). An orange border appears. With the mouse, click the top left and bottom right of the actual image. Exclude window chrome, black bars and empty space.
3. Click **启用控制** (Enable). Check that the green outline fits the picture. On a blank drawing, tap near each corner and draw a diagonal. If landscape input is reversed, stop and try the other landscape direction.
4. Calibration lasts for this session. Check it again after restarting, switching devices, rotating or resizing. **清除校准** (Reset) restores the full window bounds.

## Controls

| Panel label or gesture | How to use it |
| --- | --- |
| 鼠标 / Skydive · Mouse | Enable control. Click, hold or drag to swipe. |
| Option-drag | Hold Option before pressing the mouse button. Drag toward or away from the center to change finger spacing, or around it to rotate. |
| 触控板 · Trackpad | Enable again, move the pointer inside the outline, lift your hand and place fingers down. The top left of the trackpad maps to the top left of the image. |
| Independent contact check | In the demo, put two fingers down. Lift one and move the other. One dot should remain and follow the moving finger. |
| 发送 · Send | Focus an input on the device, lift all fingers, then send a single line of up to 128 UTF-8 bytes. Use 回车 (Return) separately. |
| 主屏 · Home / 返回 · Back / 退格 · Backspace | Back sends a swipe from the left edge. The current app determines its effect. |

Changing mode or orientation pauses control. Trackpad contact can press down without a physical click. macOS may reserve some gestures.

## Recovery

**Press Esc or click 停止控制 (Stop).** MacKVM hides the overlay, clears queued input and requests release. It cannot undo commands already sent. The firmware attempts release after roughly 500 ms without streaming touch updates. A frozen video feed can still have a live input stream. Stop manually if the picture stalls.

| Symptom | Check |
| --- | --- |
| No visible AirPlay window | Use windowed mode. Move the panel and other windows out of the way. Keep the entire mirror on one display. Try `--demo` to separate launch issues from receiver detection. |
| Dots move but the device does nothing | Check whether the title still says 预览 (Preview). Verify Bluetooth pairing, the port and firmware support for `mt`. Serial acknowledgements cannot confirm iOS acted. |
| Center is accurate but corners drift | Reset calibration and pick both corners again, excluding borders and black bars. |
| App switching or resizing stops control | Restore visibility and focus, then enable again. MacKVM detects some overlap but cannot identify every floating panel. |
| Serial timeout or rejected command | Quit, check the USB data cable, port ownership, Bluetooth and firmware, then restart. |
| Frozen mirror or a different device appears | Stop immediately. Verify that the picture updates and that the Bluetooth target still matches. MacKVM cannot inspect the image. |

## Verification

The [macOS workflow](../.github/workflows/check.yml) builds the native app, checks contact IDs, mapping, calibration and queuing, and exercises serial responses through a pseudo-terminal. A synthetic AppKit window tests overlay alignment, movement, Option-click coordinates and release on target loss. Only the pseudo-terminal test requires Python 3.

Live receiver detection, physical trackpad and Bluetooth multi-touch, iPad landscape orientation, Unicode typing and Skydive focus and click behavior still need hardware testing.
