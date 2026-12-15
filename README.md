# scrcpy Companion for Windows

Use your Android phone from your PC, even when part or all of the touch panel has stopped working. Check messages, use mobile apps beside desktop work and switch between mouse and keyboard input without picking up your phone. A computer-use assistant can interact with the visible mirror when it has your permission and supports desktop windows.

**[Download ZIP](https://github.com/OzakiKoyo/scrcpy-companion/releases/latest)** · **[简体中文](#简体中文)**

## Setup

On Windows x64, extract the ZIP. Run Check.cmd to download **[official scrcpy 5.0.1](https://github.com/Genymobile/scrcpy/releases/tag/v5.0.1)** and verify its SHA-256 before extraction. The runtime stays in %LOCALAPPDATA%\ScrcpyCompanion. Connect one Android phone via a USB data cable. Mirroring requires USB debugging and an authorized computer. If touch is broken and debugging is not authorized, try OTG.cmd or a hardware USB mouse to operate the visible phone screen first. OTG provides input only. It cannot mirror the screen or bypass Android authorization.

| Double-click | Action |
| --- | --- |
| Mirror.cmd | Mirror and control with SDK keyboard input. Close the mirror to stop. |
| Keyboard.cmd | Use a simulated physical keyboard (UHID). Close any existing Companion mirror first. |
| OTG.cmd | USB keyboard and mouse control without mirroring, subject to device and driver support. |
| Configure.cmd | Optional local setup of one numeric shortcut. Run again for the other. |
| Clear.cmd | Remove both saved values. |

## Optional shortcuts

Focus the correct phone field in the Companion mirror, then press Ctrl+Shift+X or Ctrl+Shift+Z and release. The helper sends the configured digits once, without Enter or automatic retries. Ctrl+Alt+F10 toggles three click-through visual markers designed for a portrait 1184 × 2400 screen. Adjust coordinates in Markers.ps1 for other layouts.

**Security:** Shortcuts start empty. Enter your own 1–32 digits locally in the masked prompt. Each value is protected with Windows DPAPI for the current user. Anyone controlling your unlocked Windows session can trigger it. The helper cannot tell whether a phone field is private. Use non-sensitive test values first. Do not grant an agent unattended access to payment or authentication screens. Never share .dpapi files, secrets or your ADB keys. To remove everything, close the mirror, run Clear.cmd and remove the dedicated runtime and extracted folders.

This project is a launcher, independent of Genymobile. It uses Windows PowerShell and DirectSound. Some Android versions limit simulated input or hide protected content. Test locally with Companion.ps1 -Mode Test without sending input to a phone.

---

## 简体中文
不要把睡觉前把手机放在上铺的床上！不然你就得用这个工具了，记得买个有线鼠标，或者赶在手机坏透之前连上你的蓝牙鼠标吧！
在电脑上查看并操作安卓手机，适用于触控部分失灵、完全失效，或希望电脑与手机协同工作的场景。不必拿起手机即可查看消息、使用手机应用。支持桌面窗口操作的 AI 助手也可以在获得你授权后，通过镜像窗口操作手机。

### 安装与使用

在 Windows x64 上 **[下载并解压](https://github.com/OzakiKoyo/scrcpy-companion/releases/latest)**，双击 Check.cmd。程序从 **[scrcpy 官方发布页](https://github.com/Genymobile/scrcpy/releases/tag/v5.0.1)** 下载 5.0.1 版，校验 SHA-256 后解压到 %LOCALAPPDATA%\ScrcpyCompanion。使用 USB 数据线连接一部手机。投屏需要打开 USB 调试并授权当前电脑。若触控已失效且尚未授权，可先尝试 OTG.cmd 或实体 USB 鼠标操作手机屏幕。OTG 只提供输入，不显示镜像，也不会绕过安卓授权。

| 双击运行 | 功能 |
| --- | --- |
| Mirror.cmd | 普通投屏及键鼠控制，关闭镜像窗口即可停止。 |
| Keyboard.cmd | 模拟实体键盘输入（UHID）。切换前请先关闭原镜像。 |
| OTG.cmd | 仅通过 USB 模拟键鼠，不投屏，需设备和驱动支持。 |
| Configure.cmd | 可选，为一组快捷键配置本地数字密码。再次运行可设置另一组。 |
| Clear.cmd | 清除两组已保存的值。 |

### 快捷输入与安全

确认手机输入框正确且镜像窗口在前台，按 Ctrl+Shift+X 或 Ctrl+Shift+Z 后松开。仅发送一次数字，不自动按回车、不自动重试。Ctrl+Alt+F10 可切换三个鼠标穿透标记，默认适配 1184 × 2400 竖屏，其他布局可修改 Markers.ps1 中的坐标。

两组快捷键默认均为空。请在本机隐藏输入提示中设置 1–32 位数字。数据使用 Windows DPAPI 按当前用户加密保存。能控制当前已解锁 Windows 会话的人也能触发快捷键，工具无法判断手机输入框是否保密。请先用无敏感信息的测试值验证，不要让 AI 无人值守地操作支付或身份验证页面。请勿分享 .dpapi 文件、密码或 ADB 密钥。卸载时关闭投屏、运行 Clear.cmd，再移除独立运行目录和解压目录。

本项目为独立启动工具，与 Genymobile 无隶属关系。使用 Windows PowerShell 和 DirectSound。部分安卓系统会限制模拟输入或隐藏受保护内容。可执行 Companion.ps1 -Mode Test 进行本地测试，不会向手机发送输入。
