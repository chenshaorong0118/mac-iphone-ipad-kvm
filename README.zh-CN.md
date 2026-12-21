# MacKVM · 用 Mac 原生 AirPlay 控制 iPhone 和 iPad

[English](README.md) · [macOS 自动测试](https://github.com/chenshaorong0118/mac-iphone-ipad-kvm/actions/workflows/check.yml)

MacKVM 在苹果系统的 **AirPlay Receiver 窗口** 上覆盖一层透明的 AppKit 视图。投屏由系统显示，鼠标与触控板的输入沿 USB 串口送到 ESP32-S3，再通过蓝牙 HID 传给手机或平板。MacKVM 不截屏、不录制、不转码、不启动网页服务器。实际控制需要配套硬件。

**实验版**。目标是支持窗口化 AirPlay Receiver 的 Mac（建议先在 macOS 27.3 上验证）。[苹果投屏说明](https://support.apple.com/en-mt/guide/mac-help/mchld7e543a0/mac) · [窗口模式观察记录](https://pdfu.dev/airplay-receiver-app)。旧版全屏接收器、苹果「iPhone 镜像」App 和其他接收器均不在匹配范围。自动测试不能证明真机画面与触点对齐。

## 第一次使用

Mac 需安装 Xcode Command Line Tools（可用 `xcode-select --install`）。在项目目录执行以下任一命令。

| 命令 | 效果 |
| --- | --- |
| `bash start.command --demo` | 本地模拟窗口，测试鼠标和多指，不访问串口 |
| `bash start.command` | 预览真实 AirPlay 窗口的交互范围，不发送设备输入 |
| `bash start.command --serial /dev/cu.usbmodemXXXX` | 连接指定 ESP32-S3，仍需手动启用控制 |

1. 在 Mac 系统设置打开隔空播放接收器。在 iPhone 或 iPad 控制中心选择「屏幕镜像」和你的 Mac，切换为窗口模式。
2. 让镜像窗口完整位于同一个显示器上。把 MacKVM 控制面板放在旁边，不要遮住镜像。选择设备方向。先用预览模式。
3. 点「两点校准」，用鼠标依次点**实际画面的左上角和右下角**，排除标题栏及黑边。点「启用控制」，绿色框应与画面对齐。默认未校准时使用整个窗口。
4. 鼠标模式支持点击、长按、拖动，按住 Option 拖动可模拟围绕中心的双指缩放和旋转。触控板模式下把指针移入框内，抬手后再落指。触控板按绝对位置映射，每根手指独立编号，最多五指。macOS 可能截获系统手势。
5. Esc 停止并隐藏交互层。移动或调整窗口建议先停止。尺寸或目标变化后重新校准，旋转后重新选择方向。控制面板支持主屏、返回、退格、回车和单行文字。

## 接入 ESP32-S3

使用已支持 `mt` 的 [MacKVM 固件](firmware/ihidcore_hub/ihidcore_hub.ino) 无需重新刷写。普通 Hub 固件缺少这条命令。参考 Arduino ESP32 3.3.12 与 NimBLE-Arduino，先核对板型并备份。下面只编译固件并列出 Mac 串口。

```bash
arduino-cli compile --fqbn esp32:esp32:esp32s3:USBMode=hwcdc,FlashSize=4M,PSRAM=disabled,PartitionScheme=huge_app firmware/ihidcore_hub
ls /dev/cu.usb*
```

按原项目设置，在手机或平板打开辅助功能「缩放」并保持 1×，关闭辅助触控，蓝牙配对 iHIDCore-Hub。用 USB 数据线连接板子与 Mac，退出预览，换成实际串口启动。先在空白画布验证四角、两指旋转及先抬一指。

## 边界和安全

- **确认投屏和蓝牙配对指向同一台设备**。只开一个镜像。MacKVM 只看窗口几何信息，无法识别画面冻结、黑屏、同窗口换源或所有浮层。发现异常立即按 Esc。首版不支持无人值守。
- 切换应用、窗口消失、检测到普通窗口遮挡或输入积压时会停止。Esc 无法撤销已发出的操作。串口失联后固件约 500 毫秒无触点更新会抬指。串口异常需检查设备后重新启动。
- Skydive 可尝试鼠标模式。未验证它对透明窗口的选择及焦点行为。多指输入来自 Mac 触控板，不能据此认定 Skydive 会产生五指事件。
- [旧版 Web KVM 源码](https://github.com/chenshaorong0118/mac-iphone-ipad-kvm/tree/e6ecf1a769a6a861a40f206222f90f67875b515a) 保留在历史提交中。

基于 [apple-hid-agent](https://github.com/chenshaorong0118/apple-hid-agent/tree/46b12e650a789ccecb799ad2d9f815b2070578d3) · [AGPL-3.0-or-later](LICENSE)
