# MacKVM

**用 Mac 的鼠标和触控板操作 iPhone 或 iPad。** 苹果原生 AirPlay 接收器负责显示画面。MacKVM 在画面上覆盖透明触控层，通过 ESP32-S3 把点击、拖动和多指动作发回设备。

[English](README.md) · [安装与排错](docs/guide.zh-CN.md) · [ESP32 固件](firmware/ihidcore_hub/ihidcore_hub.ino) · [macOS 自动测试](https://github.com/chenshaorong0118/mac-iphone-ipad-kvm/actions/workflows/check.yml)

```text
 iPhone / iPad ─────── AirPlay 屏幕镜像 ───────▶ Mac
       ▲                                        │
       │                                   鼠标或触控板
       │                                        │
       └──── 蓝牙 HID ───── ESP32-S3 ◀──────── USB
```

**当前是实验版。** macOS 自动测试已验证应用能编译、运行并跟随模拟窗口。真实 AirPlay 窗口、触控板多指和 Skydive 操作仍待实机验证。

## 先试双指手势

只需一台装有 Xcode 命令行工具的 Mac。无需连接手机或开发板。

```bash
git clone https://github.com/chenshaorong0118/mac-iphone-ipad-kvm.git
cd mac-iphone-ipad-kvm
bash start.command --demo
```

把控制面板移到深色演示窗口旁边，点 **启用控制**。按住 **Option** 在绿框内拖动，应该能看到两个圆点围绕中心对称移动。松开鼠标，再按 **Esc**，绿框会消失。

## 选一种启动方式

| 想做什么 | 需要准备什么 | 在项目目录运行 |
| --- | --- | --- |
| 试手势 | Mac 和 Xcode 命令行工具 | `bash start.command --demo` |
| 检查真实投屏的触控范围 | 能将原生 AirPlay 接收器切换到窗口模式的 Mac，以及 iPhone 或 iPad | `bash start.command` |
| 实际控制设备 | 在投屏基础上，用 USB 连接已装[配套固件](firmware/ihidcore_hub/ihidcore_hub.ino)的 ESP32-S3，并让它与投屏设备蓝牙配对 | `bash start.command --serial /dev/cu.usbmodemXXXX` |

最后一行要换成你的串口路径。**预览模式不会发送输入**。切换到串口模式后，需重新校准，再启用控制。[跟着指南连接第一台设备 →](docs/guide.zh-CN.md#连接设备)

## 可以怎么操作？

- **鼠标**　点击、长按、拖动。按住 Option 拖动可模拟以画面中心为轴的双指缩放和旋转。
- **触控板**　按手指在触控板上的位置映射到画面，最多跟踪五指。抬起其中一指，其他手指可以继续拖动。部分手势可能被 macOS 接管。
- **文字和按键**　发送单行中文等 Unicode 文字，或使用主屏、返回、退格和回车。
- **Skydive 等电脑操作助手**　可以尝试鼠标模式。应用失焦会暂停控制。独立多指输入来自实体触控板。

## MacKVM 能看到我的屏幕吗？

画面由 Mac 系统直接显示。MacKVM 读取窗口位置和大小，不截屏、不转码，也不开网页服务。运行时使用 Swift、AppKit 和 C 串口驱动，无需另外安装投屏接收器、浏览器、Python 或手机 App。

因此，**MacKVM 无法识别画面冻结，也无法确认画面里是哪台设备**。启用前请核对蓝牙连接和投屏来源，操作时保持有人看管。[停止控制与排错](docs/guide.zh-CN.md#停止与排错)

## 项目入口

[原生窗口](main.swift) · [触控处理](Surface.swift) · [串口通信](Serial.c) · [测试范围](docs/guide.zh-CN.md#验证范围) · [旧版 Web KVM](https://github.com/chenshaorong0118/mac-iphone-ipad-kvm/tree/e6ecf1a769a6a861a40f206222f90f67875b515a)

源自 [apple-hid-agent](https://github.com/chenshaorong0118/apple-hid-agent/tree/46b12e650a789ccecb799ad2d9f815b2070578d3)，采用 [AGPL-3.0-or-later](LICENSE) 许可。
