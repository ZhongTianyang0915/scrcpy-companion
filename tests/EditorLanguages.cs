using System;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Windows.Forms;

namespace Companion
{
    public static class EditorLanguages
    {
        static T Find<T>(Control editor, string name) where T : Control
        {
            return (T)editor.Controls.Find(name, true).Single();
        }

        static void Click(Control editor, string name)
        {
            typeof(Button).GetMethod("OnClick", BindingFlags.Instance | BindingFlags.NonPublic)
                .Invoke(Find<Button>(editor, name), new object[] { EventArgs.Empty });
        }

        static void Check(bool condition, string description)
        {
            if (!condition) throw new Exception("FAIL " + Strings.Language + ": " + description);
        }

        static void Reject(Action action, string message)
        {
            try { action(); }
            catch (InvalidOperationException error)
            {
                Check(error.Message == message, "localized exception");
                return;
            }
            throw new Exception("Expected InvalidOperationException");
        }

        public static void Run(string directory)
        {
            Check(Strings.Language == "en", "default English");
            string[] languages = { "en", "zh-CN", "zh-TW" };
            string[] titles = { "Preset shortcuts", "预设快捷键", "預設快速鍵" };
            string[] additions = { "&Add", "新增(&A)", "新增(&A)" };
            string[] invalid = {
                "Choose a valid shortcut. Ctrl+Alt+F10 is reserved.",
                "请选择有效的快捷键。Ctrl+Alt+F10 已保留。",
                "請選擇有效的快速鍵。Ctrl+Alt+F10 已保留。"
            };
            var store = new ShortcutStore(directory);
            store.List();
            store.Save(null, "Ctrl+Shift+X", "Test label 測試", "dummy text");
            for (int i = 0; i < languages.Length; i++)
            {
                Strings.Language = languages[i];
                using (var form = new ShortcutEditor(store))
                {
                    Check(form.Text == titles[i], "localized title");
                    Check(Find<Button>(form, "add").Text == additions[i], "localized accelerator");
                    var list = Find<ListView>(form, "shortcuts");
                    Check(list.AccessibleName == Strings.ConfiguredShortcuts, "localized accessible name");
                    Check(list.Columns[0].Text == Strings.Shortcut && list.Columns[1].Text == Strings.Label, "localized list headings");
                    Check(list.Items[0].Text == "Ctrl+Shift+X", "same hotkey");
                    Check(list.Items[0].SubItems[1].Text == "Test label 測試", "same user label");
                    Click(form, "add");
                    Check(Find<ComboBox>(form, "modifiers").AccessibleName == Strings.Modifiers, "modifier accessibility");
                    Check(Find<TextBox>(form, "preset").AccessibleName == Strings.PresetText, "preset accessibility");
                    Check(Find<TextBox>(form, "label").AccessibleName == Strings.VisibleLabel, "label accessibility");
                    Check(Find<Button>(form, "save").Text == Strings.Save, "localized save button");
                    Click(form, "save");
                    Check(Find<Label>(form, "editStatus").Text == Strings.ChooseKey, "localized validation");
                    Click(form, "cancelEdit");
                    Check(!form.Visible, "editor was never shown");
                }
                Reject(delegate { store.Save(null, "Ctrl+Alt+F10", "", "dummy"); }, invalid[i]);
                Reject(delegate { new ShortcutSession(null, "", "invalid usb", "1", store); }, Strings.InvalidUsbIdentity);
                Console.WriteLine("PASS " + languages[i] + " title, list, labels, accessibility, accelerators, validation and session exception");
            }
            store.Clear();
            File.WriteAllText(Path.Combine(directory, "X.dpapi"), "invalid synthetic fixture");
            foreach (string language in languages)
            {
                Strings.Language = language;
                Check(store.List().Single().Label == Strings.LegacyUnavailable, "localized legacy warning");
                Reject(delegate { store.Save(null, "Ctrl+Shift+B", "", "dummy"); }, Strings.LegacyNeedsReplacement);
                Console.WriteLine("PASS " + language + " legacy warning");
            }
            store.Clear();
            Strings.Language = "invalid";
            Check(Strings.Language == "en", "unknown language falls back to English");
        }
    }
}
