namespace Companion
{
    public static class Strings
    {
        private static string language = "en";

        public static string Language
        {
            get { return language; }
            set
            {
                language = value == "zh-CN" || value == "zh-TW" ? value : "en";
            }
        }

        private static string Select(string english, string simplified, string traditional)
        {
            if (language == "zh-CN") return simplified;
            if (language == "zh-TW") return traditional;
            return english;
        }

        public static string PresetHint { get { return Select("Use 1–128 printable ASCII characters, including spaces.", "请输入 1–128 个可打印 ASCII 字符，空格也会保留。", "請輸入 1–128 個可列印 ASCII 字元，空格也會保留。"); } }
        public static string KeepPresetHint { get { return Select("Leave blank to keep the saved preset.", "留空则保留已保存的预设。", "留白即可保留已儲存的預設內容。"); } }
        public static string PresetShortcuts { get { return Select("Preset shortcuts", "预设快捷键", "預設快速鍵"); } }
        public static string EditorUsage { get { return Select("Select the phone field in the mirror and release the shortcut keys. No Enter is sent. Anyone using this Windows session can trigger a shortcut. Test with dummy text first.", "先选中投屏里的输入框，松开快捷键后输入一次，不会发送回车。能操作当前 Windows 会话的人也能触发。请先用测试内容验证。", "先選取鏡像畫面中的手機輸入欄位，放開快速鍵後即輸入一次，不會送出 Enter。任何能操作目前 Windows 工作階段的人都能觸發。請先用測試文字驗證。"); } }
        public static string ConfiguredShortcuts { get { return Select("Configured shortcuts", "已配置的快捷键", "已設定的快速鍵"); } }
        public static string Shortcut { get { return Select("Shortcut", "快捷键", "快速鍵"); } }
        public static string Label { get { return Select("Label", "标签", "標籤"); } }
        public static string Add { get { return Select("&Add", "新增(&A)", "新增(&A)"); } }
        public static string Edit { get { return Select("&Edit", "编辑(&E)", "編輯(&E)"); } }
        public static string Clear { get { return Select("C&lear", "清除(&L)", "清除(&L)"); } }
        public static string Modifiers { get { return Select("Shortcut modifiers", "快捷键修饰键", "快速鍵修飾鍵"); } }
        public static string ShortcutKey { get { return Select("Shortcut key", "快捷键按键", "快速鍵按鍵"); } }
        public static string VisibleLabel { get { return Select("Optional, visible label", "标签（可选、可见）", "標籤（選填、可見）"); } }
        public static string VisibleLabelHeading { get { return Select("Label (optional, visible)", "标签（可选、可见）", "標籤（選填、可見）"); } }
        public static string PresetText { get { return Select("Preset text", "预设文本", "預設文字"); } }
        public static string Preset { get { return Select("Preset", "预设", "預設"); } }
        public static string Save { get { return Select("&Save", "保存(&S)", "儲存(&S)"); } }
        public static string CancelEdit { get { return Select("Ca&ncel edit", "取消编辑(&N)", "取消編輯(&N)"); } }
        public static string Close { get { return Select("Cl&ose", "关闭(&O)", "關閉(&O)"); } }
        public static string NoShortcuts { get { return Select("No shortcuts configured.", "尚未配置快捷键。", "尚未設定快速鍵。"); } }
        public static string CleanupPending { get { return Select("Saved. Old encrypted files still exist. Close older copies and save again.", "已保存，但旧加密文件仍在。请关闭旧版程序后再保存一次。", "已儲存，但舊的加密檔案仍存在。請關閉舊版程式後再儲存一次。"); } }
        public static string CannotLoad { get { return Select("Cannot load. Check your Windows account. Clear.cmd resets all presets.", "无法加载。请检查 Windows 账户。如要清空所有预设，请运行 Clear.cmd。", "無法載入。請檢查 Windows 帳戶。如要清除所有預設，請執行 Clear.cmd。"); } }
        public static string ChooseKey { get { return Select("Choose a shortcut key.", "请选择快捷键按键。", "請選擇快速鍵按鍵。"); } }
        public static string DuplicateShortcut { get { return Select("This shortcut is already configured.", "此快捷键已配置。", "此快速鍵已設定。"); } }
        public static string LabelTooLong { get { return Select("Use 32 characters or fewer for the label.", "标签最多 32 个字符。", "標籤最多 32 個字元。"); } }
        public static string CannotSave { get { return Select("Could not save the shortcut. Follow the instructions above and try again.", "无法保存快捷键，请按上方提示操作后再试。", "無法儲存快速鍵，請依上方提示操作後再試。"); } }
        public static string ClearPrompt { get { return Select("Clear {0} and its saved preset?", "清除 {0} 及其保存的预设？", "清除 {0} 及其已儲存的預設內容？"); } }
        public static string ClearTitle { get { return Select("Clear preset shortcut", "清除预设快捷键", "清除預設快速鍵"); } }
        public static string CannotClear { get { return Select("Could not clear the shortcut.", "无法清除该快捷键。", "無法清除該快速鍵。"); } }

        public static string StoreChanged { get { return Select("Shortcuts changed. Reopen the editor and try again.", "快捷键已更改。请重新打开编辑器后再试。", "快速鍵已變更。請重新開啟編輯器後再試。"); } }
        public static string StoreUnavailable { get { return Select("Cannot read the shortcuts. Check the Windows account and local settings.", "无法读取快捷键。请检查 Windows 账户和本地设置。", "無法讀取快速鍵。請檢查 Windows 帳戶及本機設定。"); } }
        public static string InvalidChord { get { return Select("Choose a valid shortcut. Ctrl+Alt+F10 is reserved.", "请选择有效的快捷键。Ctrl+Alt+F10 已保留。", "請選擇有效的快速鍵。Ctrl+Alt+F10 已保留。"); } }
        public static string InvalidText { get { return Select("Enter 1 to 128 printable ASCII characters.", "请输入 1–128 个可打印 ASCII 字符。", "請輸入 1–128 個可列印 ASCII 字元。"); } }
        public static string LegacyUnavailable { get { return Select("Unavailable — replace or remove", "不可用，请替换或移除", "無法使用，請替換或移除"); } }
        public static string LegacyNeedsReplacement { get { return Select("Replace or remove the unavailable legacy preset first.", "请先替换或移除不可用的旧版预设。", "請先替換或移除無法使用的舊版預設。"); } }
        public static string BusySettings { get { return Select("Settings are busy. Try again.", "设置正在使用中，请重试。", "設定使用中，請再試一次。"); } }
        public static string CannotUpdateSettings { get { return Select("Cannot update the local settings. Reopen the editor and check the list.", "无法更新本地设置。请重新打开编辑器并检查列表。", "無法更新本機設定。請重新開啟編輯器並檢查清單。"); } }
        public static string InvalidLabel { get { return Select("Use a label up to 32 characters.", "标签最多 32 个字符。", "標籤最多 32 個字元。"); } }
        public static string ChordAssigned { get { return Select("Shortcut already assigned. Choose another.", "此快捷键已分配，请选择其他快捷键。", "此快速鍵已指派，請選擇其他快速鍵。"); } }

        public static string InvalidUsbIdentity { get { return Select("Invalid USB identity.", "USB 设备标识无效。", "USB 裝置識別碼無效。"); } }
        public static string InvalidUsbTransport { get { return Select("Invalid USB transport.", "USB 传输通道无效。", "USB 傳輸通道無效。"); } }
        public static string CheckUsb { get { return Select("Check the USB connection.", "请检查 USB 连接。", "請檢查 USB 連線。"); } }
        public static string CannotIdentifyUsb { get { return Select("Cannot identify a single authorized USB transport.", "无法识别唯一已授权的 USB 传输通道。", "無法識別唯一已授權的 USB 傳輸通道。"); } }
        public static string InputUnavailable { get { return Select("Input unavailable.", "输入状态不可用。", "無法取得輸入狀態。"); } }
        public static string ShortcutUnavailable { get { return Select("Shortcut unavailable: {0}", "快捷键已被占用：{0}", "快速鍵已被占用：{0}"); } }
        public static string SessionWarning { get { return Select("Check the field, shortcut settings and USB device. No automatic retry.", "请检查输入框、快捷键和 USB 设备，不会自动重试。", "請檢查輸入欄位、快速鍵設定及 USB 裝置。程式不會自動重試。"); } }
        public static string AdbFailed { get { return Select("ADB failed.", "ADB 操作失败。", "ADB 操作失敗。"); } }
        public static string UsbChanged { get { return Select("USB device changed.", "USB 设备已更改。", "USB 裝置已變更。"); } }
        public static string AdbTimeout { get { return Select("ADB operation timed out.", "ADB 操作超时。", "ADB 操作逾時。"); } }
    }
}
