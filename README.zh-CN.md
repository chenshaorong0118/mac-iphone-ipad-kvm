# MacKVM · 在 Mac 上投屏并控制 iPhone 和 iPad

[English](README.md) · [macOS 编译检查](https://github.com/chenshaorong0118/mac-iphone-ipad-kvm/actions/workflows/check.yml)

MacKVM 是面向 macOS 的开源 Web KVM 原型。AirPlay 负责镜像，ESP32-S3 通过蓝牙 HID 发送触控和键盘输入。原生窗口可读取最多五个触点，实际手势效果待真机验证。

从 [apple-hid-agent 46b12e6](https://github.com/chenshaorong0118/apple-hid-agent/tree/46b12e650a789ccecb799ad2d9f815b2070578d3) 独立拆分，AGPL-3.0-or-later。保留原来的 UxPlay 接收方式、串口 v2 和四种 HID 报告。单次连接一台设备。无需模型密钥或 iOS App。

- 手机屏幕镜像 → Mac 上的 UxPlay → 内存 JPEG → 本机网页。没有桌面采集或录屏。
- Skydive 可以操作这个窗口里的按钮、文字框和鼠标。没有调用 Skydive 私有接口。鼠标按住 Option 拖动可做中心对称双指动作。
- Mac 原生窗口额外用 AppKit NSTouch 接收独立触点，按触控板绝对位置映射到整块画面。USB 串口送给 ESP32-S3，BLE Digitizer 发给手机。浏览器单独打开时没有原生触控板入口。Skydive 本身能否生成独立多指事件未验证。
- 请仅在可信网络测试，网页只绑定 127.0.0.1，AirPlay 接收器会在局域网广播。只开一个控制窗口，先确认投屏设备就是蓝牙配对设备。换设备前先断开原设备。

## 先试触点，不接设备

在 Mac 安装 Xcode Command Line Tools、Python 3.10+。进入解压目录，运行

```bash
bash start.command
```

默认离线，不启动蓝牙或 AirPlay。点击「启用原生触控板」，把指针移到测试图内，抬手后再用两指落下、旋转、分别抬起。观察圆点及右侧 mt 命令中的编号。Esc 退出并抬指。系统可能保留三指、四指切换等手势。需要测试时可在系统设置中临时关闭冲突手势。Mac 编译状态见顶部链接，尚未真机验收。

## 连真机

1. 按 [UxPlay 的 macOS 安装说明](https://github.com/FDH2/UxPlay#readme) 安装 UxPlay、GStreamer 及 libav、jpegenc、fdsink 插件。确保终端可以运行 uxplay。关闭占用相同端口的接收器。
2. 使用支持 USB CDC 的 ESP32-S3，配套源码在 firmware/ihidcore_hub。原版固件没有 mt 指令。请先备份原固件，确认板型及闪存布局后再自行决定是否刷入。参考构建命令沿用原项目配置。
   
   ```bash
   arduino-cli compile --fqbn esp32:esp32:esp32s3:USBMode=hwcdc,FlashSize=4M,PSRAM=disabled,PartitionScheme=huge_app firmware/ihidcore_hub
   ```
3. 按原项目设置，iOS/iPadOS 辅助功能开启「缩放」并维持 1×，关闭辅助触控，蓝牙配对 iHIDCore-Hub。Mac 用 USB 数据线接板。
4. 将下面串口名换成实际设备。原生窗口默认使用 18765。

```bash
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
ls /dev/cu.usb*
bash start.command --serial /dev/cu.usbmodemXXXX
```

5. 在控制中心选择屏幕镜像 → MacKVM。先选对方向，横屏 iPad 需区分左右。画面有黑边时先消除黑边并验证四角映射，再操作。先在空白画布或照片上测试。普通网页模式可单独运行下列命令，再打开 http://127.0.0.1:18765/ 。

```bash
.venv/bin/python kvm.py --serial /dev/cu.usbmodemXXXX
```

## 验证边界

- python3 -m unittest -v 检查帧解析、输入校验、串口命令和本机请求限制。浏览器测试需要 Playwright 与 Chromium，先运行 python3 kvm.py --demo，再运行 node test_web.cjs。
- mt 后跟 1–5 组 id x y，编号 0–4，坐标 0–10000。完整快照里消失的触点以旧坐标抬起。静止按住时网页续发，固件约 500 ms 无后续帧即抬指。画面超过 1 秒停止新动作。静止画面若被 AirPlay 暂停发送，也可能触发保护。
- Esc 清除等待中的动作并请求抬指，无法撤回已发出的按键或中断固件正在处理的文字。串口确认不代表 iOS 已执行。未移植原 Hub 的画面差分、AI、通话或多人控制。请勿用于无人值守操作。
- 仍需现场测 AirPlay 静态/旋转、双指同时缩放旋转、单指提前抬起、五指、失焦与拔线，以及中文输入。
## 本次构建

Windows 离线通过 Python 三项测试、Edge 演示和横屏合成 JPEG 断流测试。后者运行 node test_stream.cjs，需要测试环境另装 Pillow、Playwright 和 Chromium。未用真实手机内容。ESP32-S3 使用 Arduino ESP32 3.3.12 编译通过，程序 647649 字节，静态内存 65444 字节。若包内附有 merged.bin，它是整片布局镜像，写入可能覆盖已有配对与数据，请先备份。未实际刷板。

