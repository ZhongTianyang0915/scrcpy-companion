# scrcpy Companion for Windows

If your Android screen still lights up but taps no longer register, use your Windows keyboard and mouse to get back to your apps. For everyday use, keep messages beside your work and reply without picking up your phone. With your permission, a desktop assistant that supports computer use can also operate the mirror.

**Choose a mode.** If you have already authorized USB debugging on this PC, start with **Mirror.cmd** after setup. Otherwise, try **OTG.cmd** for input only while looking at the phone screen.

[〔↓ Download ZIP〕](https://github.com/ZhongTianyang0915/scrcpy-companion/releases/latest) · [〔→ 简体中文〕](#简体中文) · [〔→ 繁體中文〕](#繁體中文)

## Setup

On Windows x64, download the full v1.3.0 release ZIP from the link above and extract it. Double-click **QuietStart.exe**, the included .NET Framework GUI launcher, to open the dashboard through your local Windows PowerShell 5.1 with no console during normal use. **Start.cmd** also works and may briefly show a console window. If you are using a source checkout without the executable, you can run **Start.cmd** or build the launcher with **Build-Launcher.cmd**.

The language selector at the top of the dashboard offers **English**, **简体中文** and **繁體中文**. The initial selection follows your Windows display language. Your choice is remembered for your Windows user account and applied to the dashboard immediately. Relaunch any running mirror to apply the new language to it.

Choose **Check** on first use, then **Refresh**. The dashboard reads ADB status and looks for USB phone devices in Windows. A missing ADB connection alone cannot distinguish a charge-only cable from disabled debugging. Trust the computer on the phone itself. Refresh after changing cables or permissions. No USB serial numbers are shown.

The dashboard offers **Refresh**, **Mirror**, **Keyboard**, **OTG**, **Check**, **Shortcuts** and **Close**. **Check** or Check.cmd downloads [〔↗ official scrcpy 5.0.1〕](https://github.com/Genymobile/scrcpy/releases/tag/v5.0.1) and verifies its SHA-256 before extraction. The runtime stays in %LOCALAPPDATA%\ScrcpyCompanion. Connect one Android phone via a USB data cable. Mirroring requires USB debugging and an authorized computer. If touch is broken and debugging is not authorized, try OTG.cmd or a hardware USB mouse to operate the visible phone screen first. OTG provides input only. It cannot mirror the screen or bypass Android authorization.

| Double-click | Action |
| --- | --- |
| Mirror.cmd | Mirror and control with SDK keyboard input. Close the mirror to stop. |
| Keyboard.cmd | Use a simulated physical keyboard (UHID). Close any existing Companion mirror first. |
| OTG.cmd | USB keyboard and mouse control without mirroring, subject to device and driver support. |
| Configure.cmd | Open the same shortcut editor as **Shortcuts** in the dashboard. |
| Clear.cmd | Ask for confirmation, then erase this user's Companion presets, including legacy X/Z. |

## Preset shortcuts

1. Open the dashboard and choose **Shortcuts → Add**. Configuring presets is optional and no phone is needed. Choose **Ctrl+Shift** or **Ctrl+Alt** and one key from **A–Z, 0–9, F1–F10**. Ctrl+Alt+F10 is reserved for the visual markers. On layouts with AltGr, use left Alt or choose Ctrl+Shift.
2. Optionally add a **visible** label. Type a test value such as `Demo42!` into the masked field and select **Save**. Presets accept 1–128 printable ASCII characters, including spaces and punctuation. The editor rejects line breaks, non-ASCII input and duplicate combinations. Keep passwords out of labels.
3. Start **Mirror** or **Keyboard**. Select a harmless field on your phone inside the mirror. Press the shortcut, release all keys and pause briefly without moving the mouse. Make sure the test arrives exactly once before saving a real PIN or password. **OTG** has no preset support.
4. Choose **Edit** to remap a shortcut or replace its text. Leaving the preset blank while editing keeps it unchanged. **Clear** removes only the selected entry. Since v1.2, the running mirror refreshes its bindings when you return to it. If another app owns a combination, Companion reports the conflict. Choose a different one.

The helper sends digits as Android key events and other text through Android's text input command. It checks the foreground mirror, waits for release, and rechecks the single authorized USB connection and its transport ID. Input during the settling interval can cancel the action. There is no automatic Enter or retry. Some phones submit a PIN as soon as the final digit arrives. Some Android lock screens, keyboard layouts and apps may block or change simulated input. The helper cannot verify which phone field has focus or bypass a lock or USB authorization.

### Privacy and upgrades

A fresh installation has no presets. Companion uses Windows [〔↗ current-user DPAPI〕](https://learn.microsoft.com/en-us/windows/win32/api/dpapi/nf-dpapi-cryptprotectdata) under `%LOCALAPPDATA%\ScrcpyCompanion`. It sends presets via ADB standard input without copying them to the clipboard or putting them on the Windows command line. The value must be readable during input and may be visible to software on the phone. **Anyone controlling the unlocked Windows session can trigger shortcuts.** Use only with your own trusted PC and phone. Avoid unattended remote control and sensitive payment screens. Never share the settings folder, `.dpapi` files or ADB keys.

For v1.1 users, close the old dashboard and mirror and extract the full new ZIP. Under the same Windows profile, Ctrl+Shift+X and Ctrl+Shift+Z continue to work. The first successful save or removal migrates the legacy files to the new encrypted store. Older releases cannot read the new format. To remove the settings, close the mirror and use **Clear.cmd**. To uninstall, also remove the dedicated runtime and extracted folders.

Ctrl+Alt+F10 toggles three click-through markers calibrated for a portrait 1184 × 2400 display. See `Markers.ps1` for their positions. This project is independent of Genymobile and uses Windows PowerShell 5.1 and DirectSound. Run `powershell.exe -NoProfile -STA -File .\Companion.ps1 -Mode Test` and `powershell.exe -NoProfile -STA -File .\Dashboard.ps1 -SelfTest` for isolated tests with synthetic data and no phone input.

---

## 简体中文

安卓手机还能显示，但触控部分或完全失灵？用 Windows 电脑的键盘和鼠标操作手机。平时也可以把手机消息窗口和电脑上的工作窗口并排放，边工作边回复。经你授权，支持桌面操作的 AI 助手也能通过投屏窗口使用手机应用。

**如何选模式**　已在这台电脑上授权 USB 调试，完成安装后用 **Mirror.cmd** 投屏。还没授权，可以先试 **OTG.cmd**，此时需要看着手机屏幕操作。

> 睡觉前别把手机放在上铺的床上！不然你就得用这个工具了。记得买个有线鼠标，或者趁手机还能操作时先连上蓝牙鼠标吧！

### 安装与使用

在 Windows x64 上 [〔↓ 下载完整的 v1.3.0 发布 ZIP〕](https://github.com/ZhongTianyang0915/scrcpy-companion/releases/latest) 并解压，双击 **QuietStart.exe** 打开图形面板。这是随发布包附带的 .NET Framework 图形启动器，通过本机的 Windows PowerShell 5.1 启动，正常使用时不会显示控制台窗口。也可以双击 **Start.cmd**，可能会短暂显示控制台窗口。如果你使用的是不含该可执行文件的源代码副本，可以直接运行 **Start.cmd**，也可运行 **Build-Launcher.cmd** 来构建启动器。

面板顶部可以切换 **English**、**简体中文** 和 **繁體中文**。首次使用时自动沿用 Windows 显示语言，之后记住当前 Windows 用户的选择。切换后面板立即更新，正在运行的投屏需要重新启动才会应用新语言。

首次使用先点**安装或验证**，完成后点**刷新**。面板检查 ADB 状态以及 Windows 是否识别到 USB 手机。仅凭 ADB 无设备记录，无法确定是充电线还是未打开 USB 调试。请在手机上完成授权，重新接线或授权后再刷新。面板不显示设备序列号。

面板提供**刷新、投屏、实体键盘模式、OTG 仅输入、安装或验证、快捷键、关闭**。点击**安装或验证**或双击 Check.cmd，程序从 [〔↗ scrcpy 官方发布页〕](https://github.com/Genymobile/scrcpy/releases/tag/v5.0.1) 下载 5.0.1 版，校验 SHA-256 后解压到 %LOCALAPPDATA%\ScrcpyCompanion。使用 USB 数据线连接一部手机。投屏需要打开 USB 调试并授权当前电脑。若触控已失效且尚未授权，可先尝试 OTG.cmd 或实体 USB 鼠标操作手机屏幕。OTG 只提供输入，不显示镜像，也不会绕过安卓授权。

| 双击运行 | 功能 |
| --- | --- |
| Mirror.cmd | 普通投屏及键鼠控制，使用 SDK 键盘输入。关闭镜像窗口即可停止。 |
| Keyboard.cmd | 模拟实体键盘输入（UHID）。切换前请先关闭原镜像。 |
| OTG.cmd | 仅通过 USB 模拟键鼠，不投屏，需设备和驱动支持。 |
| Configure.cmd | 打开与面板“快捷键”按钮相同的设置窗口。 |
| Clear.cmd | 确认后清空当前用户的所有 Companion 预设，包含旧版 X、Z。 |

### 设置预设快捷键

1. 打开图形面板，选择**快捷键 → 新增**。设置预设是可选的，无需连接手机。选择 **Ctrl+Shift** 或 **Ctrl+Alt**，再搭配 **A–Z、0–9、F1–F10** 中的一个键。Ctrl+Alt+F10 保留给辅助标记。使用 AltGr 键盘布局时，请选左 Alt 或 Ctrl+Shift。
2. 标签会显示在列表里，可以不填，切勿把密码写在标签里。在遮罩输入框里输入测试内容，例如 `Demo42!`，点击**保存**。支持 1～128 个可打印 ASCII 字符，包含英文字母、数字、空格和标点。换行、中文、表情和重复组合会被拒绝。
3. 打开**投屏**或**实体键盘模式**，先选中手机上的普通输入框。按下快捷键，全部松开，稍等片刻，期间不要移动鼠标。确认测试内容准确且只输入一次后，再考虑保存自己的 PIN 或密码。**OTG 仅输入**模式不支持预设。
4. 选择**编辑**可以改键或替换内容。编辑时预设框留空会保留原值。**清除**只删除所选项。从 v1.2 开始，切回正在运行的投屏窗口后会重新读取设置。如提示快捷键被其他程序占用，请换一组。

纯数字通过 Android 数字按键输入，其他内容通过 Android 文本命令输入。工具检查投屏窗口是否在前台，等待按键松开，并复查唯一已授权的 USB 设备及本次连接标识。等待时有新操作可能取消本次输入。程序不发送回车，也不会自动重试。部分手机在输完最后一位 PIN 时会自动提交。锁屏、键盘布局或应用可能限制模拟输入，工具无法识别手机里当前选中了哪个输入框，也不会绕过锁屏或 USB 授权。

### 隐私与升级

首次安装没有预设。配置保存在 `%LOCALAPPDATA%\ScrcpyCompanion`，使用 [〔↗ Windows 当前用户 DPAPI〕](https://learn.microsoft.com/zh-cn/windows/win32/api/dpapi/nf-dpapi-cryptprotectdata) 加密。预设通过 ADB 标准输入发送，不写入剪贴板或 Windows 命令行。输入时内容需要解密，手机上的软件可能看到它。**能控制当前已解锁 Windows 会话的人也能触发快捷键。** 仅在自己的可信电脑和手机上使用，避免无人值守的远程控制和敏感支付场景。请勿分享配置目录、`.dpapi` 文件或 ADB 密钥。

从 v1.1 升级时，请关闭旧面板和投屏，完整解压新版。使用同一个 Windows 用户即可继续使用 Ctrl+Shift+X 和 Ctrl+Shift+Z。第一次成功保存或删除时才会迁移到新的加密配置，旧版无法读取新格式。清空配置请关闭投屏后运行 **Clear.cmd**。如需卸载，再删除专用运行目录和解压目录。

Ctrl+Alt+F10 切换三个鼠标穿透标记，默认适配 1184 × 2400 竖屏，位置见 `Markers.ps1`。本项目为独立启动工具，与 Genymobile 无隶属关系。使用 Windows PowerShell 5.1 和 DirectSound。运行 `powershell.exe -NoProfile -STA -File .\Companion.ps1 -Mode Test` 和 `powershell.exe -NoProfile -STA -File .\Dashboard.ps1 -SelfTest` 可使用虚构数据做隔离测试，不会向手机输入。

---

## 繁體中文

Android 手機還能顯示畫面，但觸控部分或完全失效？使用 Windows 電腦的鍵盤和滑鼠操作手機。平時也可以將手機的訊息視窗與電腦上的工作視窗並排，一邊工作一邊回覆訊息。經你授權，支援電腦操作的 AI 助理也可以透過投放視窗使用手機應用程式。

**如何選擇模式**　如果已在這臺電腦上授權 USB 偵錯，完成安裝後可使用 **Mirror.cmd** 投放螢幕。如果尚未授權，可以先試 **OTG.cmd**，此時需要看著手機螢幕操作。

> 睡覺前別把手機放在上鋪的床上！不然你就得用這個工具了。記得買個有線滑鼠，或趁手機還能操作時先連上藍牙滑鼠吧！

### 安裝與使用

在 Windows x64 上 [〔↓ 下載完整的 v1.3.0 發行 ZIP 檔〕](https://github.com/ZhongTianyang0915/scrcpy-companion/releases/latest) 並解壓縮，按兩下 **QuietStart.exe** 開啟圖形介面。這是發行套件內附的 .NET Framework 圖形啟動程式，透過本機的 Windows PowerShell 5.1 啟動，正常使用時不會顯示命令列視窗。也可以執行 **Start.cmd**，可能會短暫顯示命令列視窗。如果你使用的是未包含執行檔的原始碼，可以直接執行 **Start.cmd**，也可以執行 **Build-Launcher.cmd** 建置啟動程式。

主介面上方可切換 **English**、**简体中文** 和 **繁體中文**。首次使用時會依 Windows 顯示語言自動選擇，之後會記住目前 Windows 使用者的設定。切換時主介面立即更新，已開啟的投放視窗需重新啟動才會套用新語言。

首次使用時，先按**安裝或驗證**，完成後按**重新整理**。程式會檢查 ADB 狀態，以及 Windows 是否辨識到透過 USB 連線的手機。僅憑 ADB 找不到裝置的結果，無法確定是 USB 線材僅支援充電，還是未啟用 USB 偵錯。請在手機上完成授權，更換線材或重新授權後再重新整理。介面不顯示裝置序號。

主介面提供**重新整理、投放螢幕、實體鍵盤模式、OTG 僅輸入、安裝或驗證、快速鍵、關閉**。按**安裝或驗證**或執行 Check.cmd，程式會從 [〔↗ scrcpy 官方發行頁面〕](https://github.com/Genymobile/scrcpy/releases/tag/v5.0.1) 下載 5.0.1 版，驗證 SHA-256 後解壓縮至 %LOCALAPPDATA%\ScrcpyCompanion。使用 USB 資料傳輸線連接一部手機。投放螢幕需要啟用 USB 偵錯並授權目前電腦。如果觸控已失效且尚未授權，可先嘗試 OTG.cmd 或實體 USB 滑鼠操作手機。OTG 只提供輸入功能，無法投放畫面或略過 Android 授權。

| 按兩下執行 | 功能 |
| --- | --- |
| Mirror.cmd | 投放螢幕與鍵鼠控制，使用 SDK 鍵盤輸入。關閉投放視窗即可停止。 |
| Keyboard.cmd | 模擬實體鍵盤輸入（UHID）。切換前請先關閉已開啟的 Companion 投放視窗。 |
| OTG.cmd | 透過 USB 模擬鍵盤及滑鼠輸入，需裝置及驅動程式支援。 |
| Configure.cmd | 開啟與主介面「快速鍵」相同的設定視窗。 |
| Clear.cmd | 確認後清除目前使用者的所有 Companion 預設內容，包含舊版 X、Z。 |

### 設定預設快速鍵

1. 開啟主介面，選擇**快速鍵 → 新增**。設定預設內容是選用功能，無須連接手機。選擇 **Ctrl+Shift** 或 **Ctrl+Alt**，再搭配 **A–Z、0–9、F1–F10** 中的一個按鍵。Ctrl+Alt+F10 保留給輔助標記。使用 AltGr 鍵盤配置時，請使用左 Alt 或 Ctrl+Shift。
2. 標籤會顯示於清單中，可以留空，請勿將密碼寫在標籤中。於遮蔽輸入欄位輸入測試內容，例如 `Demo42!`，再選擇**儲存**。預設內容僅接受 1～128 個可列印的 ASCII 字元，包括英文字母、數字、空格與標點符號。換行、中文、表情符號及重複的按鍵組合都會被拒絕。
3. 開啟**投放螢幕**或**實體鍵盤模式**，先選取手機上的一般輸入欄位。按下快速鍵，放開所有按鍵後稍候片刻，其間不要移動滑鼠。確認測試內容正確且僅輸入一次後，再考慮儲存自己的 PIN 碼或密碼。**OTG 僅輸入**模式不支援預設內容。
4. 選擇**編輯**可變更快速鍵或替換文字。編輯時將預設內容欄位留空，即可保留原值。**清除**只會刪除選取的項目。切回投放視窗後，v1.2 起的投放程式會重新讀取設定。若提示快速鍵已被其他程式占用，請改用另一組。

純數字透過 Android 按鍵事件輸入，其他文字透過 Android 的文字輸入命令輸入。工具會檢查投放視窗是否在前景，等待按鍵放開，並再次確認唯一已授權的 USB 裝置及其連線識別碼。等候期間有新的輸入操作，可能取消本次輸入。程式不會傳送 Enter，也不會自動重試。部分手機在輸入 PIN 碼的最後一位時會自動提交。鎖定畫面、鍵盤配置或應用程式可能限制或改變模擬輸入，工具無法確認手機目前選取的欄位，也無法略過鎖定畫面或 USB 授權。

### 隱私與升級

首次安裝時沒有預設內容。Companion 將設定儲存在 `%LOCALAPPDATA%\ScrcpyCompanion`，並以 [〔↗ Windows 目前使用者 DPAPI〕](https://learn.microsoft.com/zh-tw/windows/win32/api/dpapi/nf-dpapi-cryptprotectdata) 加密。預設內容透過 ADB 標準輸入傳送，不會複製到剪貼簿或寫入 Windows 命令列。輸入時需要解密，手機上的軟體可能讀取到內容。**任何能控制目前已解鎖 Windows 工作階段的人，都能觸發快速鍵。** 請僅在自己信任的電腦及手機上使用，避免無人看管的遠端控制和敏感的付款情境。請勿分享設定資料夾、`.dpapi` 檔案或 ADB 金鑰。

從 v1.1 升級時，請先關閉舊版主介面及投放視窗，再完整解壓縮新版 ZIP 檔。使用同一個 Windows 使用者帳戶，就能繼續使用 Ctrl+Shift+X 和 Ctrl+Shift+Z。第一次成功儲存或刪除時，才會將舊檔案移轉至新的加密格式。舊版無法讀取新格式。如需清除設定，請關閉投放視窗後執行 **Clear.cmd**。如需解除安裝，再刪除專用的執行環境及解壓縮後的資料夾。

Ctrl+Alt+F10 可切換三個不會攔截滑鼠點擊的標記，預設適用於 1184 × 2400 的直向螢幕。位置請參閱 `Markers.ps1`。本專案是獨立的啟動工具，與 Genymobile 無隸屬關係。程式使用 Windows PowerShell 5.1 和 DirectSound。執行 `powershell.exe -NoProfile -STA -File .\Companion.ps1 -Mode Test` 和 `powershell.exe -NoProfile -STA -File .\Dashboard.ps1 -SelfTest` 可使用模擬資料進行隔離測試，過程不會對手機進行輸入。
