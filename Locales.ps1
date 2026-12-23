# Windows PowerShell may report the host language instead of the user's display language.
function Get-CompanionLanguage {
    param([string]$Path=(Join-Path $env:LOCALAPPDATA 'ScrcpyCompanion\language.txt'),[string]$WindowsName)
    try {
        if([IO.File]::Exists($Path) -and ([IO.FileInfo]$Path).Length -le 64){
            $saved=[IO.File]::ReadAllText($Path).Trim()
            if($saved -cin 'en','zh-CN','zh-TW'){return $saved}
        }
    } catch { }
    if(!$WindowsName){
        try {
            if(!('Companion.DisplayLanguage' -as [type])){
                Add-Type -Namespace Companion -Name DisplayLanguage -MemberDefinition '[System.Runtime.InteropServices.DllImport("kernel32.dll")] public static extern ushort GetUserDefaultUILanguage();'
            }
            $WindowsName=[Globalization.CultureInfo]::GetCultureInfo([Companion.DisplayLanguage]::GetUserDefaultUILanguage()).Name
        } catch { $WindowsName=[Globalization.CultureInfo]::CurrentUICulture.Name }
    }
    if($WindowsName -match '^zh-(TW|HK|MO|Hant|CHT)(-|$)'){return 'zh-TW'}
    if($WindowsName -match '^zh(-|$)'){return 'zh-CN'}
    return 'en'
}

function Save-CompanionLanguage {
    param([ValidateSet('en','zh-CN','zh-TW')][string]$Language,
          [string]$Path=(Join-Path $env:LOCALAPPDATA 'ScrcpyCompanion\language.txt'))
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
    [IO.File]::WriteAllText($Path,$Language,[Text.Encoding]::ASCII)
}

function Get-CompanionText {
    param([ValidateSet('en','zh-CN','zh-TW')][string]$Language)
    $i=@('en','zh-CN','zh-TW').IndexOf($Language)
    $labels=@{
        Language=@('Language','语言','語言')
        Refresh=@('Refresh','刷新','重新整理')
        Mirror=@('Mirror','投屏','投放螢幕')
        Keyboard=@('Keyboard','实体键盘模式','實體鍵盤模式')
        OTG=@('OTG input only','OTG 仅输入','OTG 僅輸入')
        Check=@('Check','安装或验证','安裝或驗證')
        Shortcuts=@('Shortcuts','快捷键','快速鍵')
        Close=@('Close','关闭','關閉')
        Hint=@('Keyboard simulates a physical keyboard while mirroring. OTG provides input only. It cannot mirror or grant USB authorization.',
               '实体键盘模式可在投屏时模拟外接键盘。OTG 仅支持键鼠输入，不显示手机画面，也不能代替手机授权。',
               '實體鍵盤模式可在投放時模擬外接鍵盤。OTG 僅支援鍵盤和滑鼠輸入，無法顯示手機畫面或代替手機授權。')
        Missing=@('Not installed','尚未安装','尚未安裝')
        Multiple=@('Multiple devices','连接了多台设备','已連接多部裝置')
        NoAdb=@('No ADB connection','未检测到调试连接','未偵測到偵錯連線')
        NoDevice=@('No device','未连接设备','未連接裝置')
        Authorize=@('Authorization needed','等待手机授权','等待手機授權')
        Offline=@('Offline','设备离线','裝置離線')
        Mode=@('Check device mode','设备模式异常','裝置模式異常')
        NoUsb=@('USB not confirmed','未确认有线连接','未確認有線連線')
        Ready=@('Connected','已连接','已連線')
        Checking=@('Checking…','正在检测…','正在偵測…')
        Error=@('Check failed','检测失败','偵測失敗')
        Timeout=@('Check timed out','检测超时','偵測逾時')
        HelpMissing=@('Select Check to download and verify scrcpy.','请点击“安装或验证”，下载并校验投屏组件。','請按一下「安裝或驗證」，下載並驗證投放元件。')
        HelpMultiple=@('Connect only one USB phone. Disconnect other devices and close emulators.','请只保留一部通过 USB 连接的手机，断开其他设备并关闭模拟器。','請只保留一部以 USB 連接的手機，拔除其他裝置並關閉模擬器。')
        HelpNoAdb=@('Phone detected. Check USB debugging and the ADB driver.','已检测到手机。请确认手机已开启 USB 调试，并检查电脑上的 ADB 驱动。','已偵測到手機。請確認手機已啟用 USB 偵錯，並檢查電腦上的 ADB 驅動程式。')
        HelpNoDevice=@('Connect a phone with a data cable. Check the USB port, driver and USB debugging.','请用数据线连接手机，检查 USB 接口和驱动，并确认已开启 USB 调试。','請用傳輸線連接手機，檢查 USB 連接埠和驅動程式，並確認已啟用 USB 偵錯。')
        HelpAuthorize=@('Allow USB debugging on the phone. If touch is unavailable, try a USB mouse or OTG.','请在手机上允许这台电脑进行 USB 调试。如果触屏失灵，可先用鼠标或 OTG 模式操作手机。','請在手機上允許這台電腦進行 USB 偵錯。若觸控失效，可先用滑鼠或 OTG 模式操作手機。')
        HelpOffline=@('Reconnect the cable, unlock the phone and select Refresh.','请重新插拔数据线，解锁手机后点击“刷新”。','請重新插拔傳輸線，解鎖手機後按一下「重新整理」。')
        HelpMode=@('Start Android normally before mirroring.','请先让手机正常启动并进入安卓系统。','請先讓手機正常啟動並進入 Android 系統。')
        HelpNoUsb=@('Check the USB cable, close emulators and select Refresh.','请检查 USB 数据线，关闭模拟器后点击“刷新”。','請檢查 USB 傳輸線，關閉模擬器後按一下「重新整理」。')
        HelpReady=@('One authorized phone is connected. Select Mirror to control it from this PC.','手机已授权。选择“投屏”即可用电脑操作手机。','手機已授權。選擇「投放螢幕」即可用電腦操作手機。')
        HelpChecking=@('Waiting for ADB to respond.','正在等待 ADB 响应。','正在等候 ADB 回應。')
        HelpError=@('The connection check failed. Check the USB driver and try again.','连接检测失败。请检查 USB 驱动后重试。','連線偵測失敗。請檢查 USB 驅動程式後再試一次。')
        HelpTimeout=@('ADB took too long to respond. Select Refresh to try again.','等待 ADB 响应超时。请点击“刷新”重试。','等候 ADB 回應逾時。請按一下「重新整理」再試一次。')
        SaveError=@('Cannot save the language. Check folder permissions.','无法保存语言设置，请检查文件夹权限。','無法儲存語言設定，請檢查資料夾權限。')
        StartError=@('Cannot start this mode. Check the launcher files.','无法启动所选模式，请检查启动器文件。','無法啟動所選模式，請檢查啟動程式檔案。')
        ConfigureError=@('Cannot open shortcuts. Extract the full ZIP and try again.','无法打开快捷键设置，请完整解压安装包后重试。','無法開啟快速鍵設定，請完整解壓縮後再試一次。')
        ClearPrompt=@('Delete all saved shortcuts and presets for this Windows account?','确定要清除当前 Windows 账户保存的所有快捷键和预设内容吗？','確定要清除目前 Windows 帳戶儲存的所有快速鍵和預設內容嗎？')
        ClearError=@('Could not clear the presets.','未能清除预设。','無法清除預設內容。')
        CheckError=@('Installation or verification failed. Check the network and installation files.','安装或验证失败，请检查网络和安装文件。','安裝或驗證失敗，請檢查網路和安裝檔。')
        CheckOK=@('scrcpy is ready. Select Refresh.','安装验证通过，请点击“刷新”。','安裝驗證通過，請按一下「重新整理」。')
        OTGError=@('Could not start OTG. Check the USB connection and driver.','无法启动 OTG 模式，请检查 USB 连接和驱动。','無法啟動 OTG 模式，請檢查 USB 連線與驅動程式。')
        MirrorError=@('Check USB authorization and close any other Companion mirror.','无法启动投屏。请检查 USB 授权，并确认没有其他投屏正在运行。','無法投放螢幕。請檢查 USB 授權，並確認沒有其他投放視窗正在執行。')
        MirrorTimeout=@('ADB took too long to start. Try again shortly.','ADB 启动超时，请稍后重试。','ADB 啟動逾時，請稍後再試。')
        MirrorActive=@('Close the active Companion mirror first.','请先关闭当前投屏窗口。','請先關閉目前的投放視窗。')
        MirrorHint=@('Close the mirror to stop. Select the correct phone field before using shortcuts.','关闭投屏窗口即可停止。使用快捷键前，请先选中手机上的目标输入框。','關閉投放視窗即可停止。使用快速鍵前，請先選取手機上的目標輸入欄位。')
    }
    $out=@{}
    foreach($key in $labels.Keys){$out[$key]=$labels[$key][$i]}
    return $out
}
