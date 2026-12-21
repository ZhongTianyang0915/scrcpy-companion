using System;
using System.Drawing;
using System.Windows.Forms;

namespace Companion
{
    public sealed class ShortcutEditor : Form
    {
        private readonly ShortcutStore store;
        private readonly ListView shortcuts;
        private readonly Button add;
        private readonly Button edit;
        private readonly Button clear;
        private readonly TableLayoutPanel editPanel;
        private readonly ComboBox modifiers;
        private readonly ComboBox key;
        private readonly TextBox label;
        private readonly TextBox preset;
        private readonly Label listStatus;
        private readonly Label editStatus;
        private readonly Label presetHint;

        private bool editing;
        private bool listLoaded;
        private string previousChord;

        public ShortcutEditor(ShortcutStore store)
        {
            if (store == null)
                throw new ArgumentNullException("store");
            this.store = store;

            Text = Strings.PresetShortcuts;
            Font = SystemFonts.MessageBoxFont;
            StartPosition = FormStartPosition.CenterParent;
            AutoScaleDimensions = new SizeF(96, 96);
            AutoScaleMode = AutoScaleMode.Dpi;
            ClientSize = new Size(700, 590);
            MinimizeBox = false;
            MaximizeBox = false;
            ShowInTaskbar = false;

            var viewport = new Panel { AutoScroll = true, Dock = DockStyle.Fill };
            var layout = Stack(1);
            layout.Dock = DockStyle.Top;
            layout.Padding = new Padding(18, 14, 18, 14);
            viewport.Controls.Add(layout);
            Controls.Add(viewport);

            var usage = Note(
                Strings.EditorUsage);
            layout.Controls.Add(usage);

            shortcuts = new ListView
            {
                Name = "shortcuts",
                AccessibleName = Strings.ConfiguredShortcuts,
                Dock = DockStyle.Top,
                Height = 112,
                View = View.Details,
                FullRowSelect = true,
                HideSelection = false,
                MultiSelect = false,
                HeaderStyle = ColumnHeaderStyle.Nonclickable
            };
            shortcuts.Columns.Add(Strings.Shortcut, 215);
            shortcuts.Columns.Add(Strings.Label, 420);
            shortcuts.SizeChanged += delegate { SizeColumns(); };
            shortcuts.SelectedIndexChanged += delegate { UpdateActions(); };
            shortcuts.ItemActivate += delegate { EditSelected(); };
            layout.Controls.Add(shortcuts);

            listStatus = Note("");
            listStatus.Visible = false;
            layout.Controls.Add(listStatus);

            add = Action("add", Strings.Add, delegate { BeginEdit(null); });
            edit = Action("edit", Strings.Edit, delegate { EditSelected(); });
            clear = Action("clear", Strings.Clear, delegate { ClearSelected(); });
            layout.Controls.Add(Buttons(add, edit, clear));

            editPanel = Stack(2);
            editPanel.Margin = new Padding(3, 8, 3, 8);
            editPanel.Padding = new Padding(10);
            editPanel.BorderStyle = BorderStyle.FixedSingle;
            editPanel.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
            editPanel.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            editPanel.Visible = false;

            modifiers = Selector("modifiers", Strings.Modifiers, 140);
            key = Selector("key", Strings.ShortcutKey, 76);
            modifiers.Items.AddRange(new object[] { "Ctrl+Shift", "Ctrl+Alt" });
            modifiers.SelectedIndexChanged += delegate { SetAvailableKeys(); };
            var chordFields = Buttons(modifiers, key);
            chordFields.Margin = Padding.Empty;
            Row(Strings.Shortcut, chordFields);

            label = Field("label", Strings.VisibleLabel, 33);
            Row(Strings.VisibleLabelHeading, label);
            preset = Field("preset", Strings.PresetText, 129);
            preset.UseSystemPasswordChar = true;
            preset.ShortcutsEnabled = false;
            Row(Strings.Preset, preset);

            presetHint = Note(Strings.PresetHint);
            Span(presetHint);
            editStatus = Note("");
            editStatus.Name = "editStatus";
            editStatus.Visible = false;
            Span(editStatus);
            Span(Buttons(
                Action("save", Strings.Save, delegate { SaveChanges(); }),
                Action("cancelEdit", Strings.CancelEdit, delegate { EndEdit(); })));
            layout.Controls.Add(editPanel);

            layout.Controls.Add(Buttons(Action("close", Strings.Close, delegate { Close(); })));
            layout.SizeChanged += delegate
            {
                int width = Math.Max(1, layout.ClientSize.Width - layout.Padding.Horizontal - 12);
                usage.MaximumSize = listStatus.MaximumSize = new Size(width, 0);
                presetHint.MaximumSize = editStatus.MaximumSize = new Size(Math.Max(1, width - editPanel.Padding.Horizontal - 12), 0);
            };

            RefreshList(null);
            Shown += delegate { FitRows(); };
        }

        private void FitRows()
        {
            if (!TopLevel || !Visible) return;
            var area = Screen.FromControl(this).WorkingArea;
            var layout = Controls[0].Controls[0];
            layout.PerformLayout();
            int target = layout.Height + (Height - ClientSize.Height) + 6;
            int oldHeight = Height;
            Height = Math.Min(target, area.Height);
            Top = Math.Max(area.Top, Math.Min(area.Bottom - Height, Top + (oldHeight - Height) / 2));
        }

        protected override bool ProcessDialogKey(Keys keyData)
        {
            if (keyData == Keys.Enter && editing)
                return true;
            if (keyData == Keys.Escape)
            {
                if (editing) EndEdit();
                else Close();
                return true;
            }
            return base.ProcessDialogKey(keyData);
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            base.OnFormClosing(e);
            if (!e.Cancel)
                preset.Clear();
        }

        private static TableLayoutPanel Stack(int columns)
        {
            return new TableLayoutPanel
            {
                AutoSize = true,
                AutoSizeMode = AutoSizeMode.GrowAndShrink,
                ColumnCount = columns,
                Dock = DockStyle.Top
            };
        }

        private static FlowLayoutPanel Buttons(params Control[] controls)
        {
            var row = new FlowLayoutPanel
            {
                AutoSize = true,
                AutoSizeMode = AutoSizeMode.GrowAndShrink,
                Dock = DockStyle.Top,
                WrapContents = true
            };
            row.Controls.AddRange(controls);
            return row;
        }

        private static Button Action(string name, string caption, EventHandler click)
        {
            var button = new Button
            {
                Name = name,
                Text = caption,
                AutoSize = true,
                Padding = new Padding(8, 3, 8, 3),
                UseVisualStyleBackColor = true
            };
            button.Click += click;
            return button;
        }

        private static Label Note(string text)
        {
            return new Label { Text = text, AutoSize = true, Margin = new Padding(3, 6, 3, 8) };
        }

        private static ComboBox Selector(string name, string accessibleName, int width)
        {
            return new ComboBox
            {
                Name = name,
                AccessibleName = accessibleName,
                DropDownStyle = ComboBoxStyle.DropDownList,
                Width = width
            };
        }

        private static TextBox Field(string name, string accessibleName, int maximum)
        {
            // Allow one extra character so overly long inputs can be rejected instead of silently saved.
            return new TextBox
            {
                Name = name,
                AccessibleName = accessibleName,
                MaxLength = maximum,
                Anchor = AnchorStyles.Left | AnchorStyles.Right
            };
        }

        private void Row(string caption, Control field)
        {
            var title = Note(caption);
            title.Anchor = AnchorStyles.Left;
            editPanel.Controls.Add(title);
            editPanel.Controls.Add(field);
        }

        private void Span(Control control)
        {
            editPanel.Controls.Add(control);
            editPanel.SetColumnSpan(control, 2);
        }

        private void SizeColumns()
        {
            int available = Math.Max(0, shortcuts.ClientSize.Width - SystemInformation.VerticalScrollBarWidth);
            shortcuts.Columns[0].Width = available * 2 / 5;
            shortcuts.Columns[1].Width = available - shortcuts.Columns[0].Width;
        }

        private void SetAvailableKeys()
        {
            string oldKey = key.SelectedItem as string;
            key.BeginUpdate();
            try
            {
                key.Items.Clear();
                for (char character = 'A'; character <= 'Z'; character++)
                    key.Items.Add(character.ToString());
                for (char character = '0'; character <= '9'; character++)
                    key.Items.Add(character.ToString());
                int lastFunctionKey = modifiers.SelectedIndex == 1 ? 9 : 10;
                for (int index = 1; index <= lastFunctionKey; index++)
                    key.Items.Add("F" + index);
                key.SelectedIndex = oldKey == null ? -1 : key.Items.IndexOf(oldKey);
            }
            finally
            {
                key.EndUpdate();
            }
        }

        private void RefreshList(string selectedChord)
        {
            listLoaded = false;
            listStatus.Visible = false;
            shortcuts.BeginUpdate();
            try
            {
                shortcuts.Items.Clear();
                foreach (ShortcutInfo info in store.List())
                {
                    var item = new ListViewItem(info.Chord);
                    item.SubItems.Add(info.Label ?? "");
                    shortcuts.Items.Add(item);
                    if (info.Chord == selectedChord)
                        item.Selected = true;
                }
                listLoaded = true;
                if (shortcuts.Items.Count == 0)
                    SetStatus(listStatus, Strings.NoShortcuts);
                if (store.CleanupPending)
                    SetStatus(listStatus, Strings.CleanupPending);
            }
            catch (InvalidOperationException)
            {
                SetStatus(listStatus, Strings.CannotLoad);
            }
            finally
            {
                shortcuts.EndUpdate();
                SizeColumns();
                UpdateActions();
            }
        }

        private void UpdateActions()
        {
            shortcuts.Enabled = add.Enabled = listLoaded && !editing;
            edit.Enabled = clear.Enabled = add.Enabled && shortcuts.SelectedItems.Count == 1;
        }

        private void EditSelected()
        {
            if (edit.Enabled)
                BeginEdit(shortcuts.SelectedItems[0]);
        }

        private void BeginEdit(ListViewItem item)
        {
            if (editing || !listLoaded)
                return;

            previousChord = item == null ? null : item.Text;
            editing = true;
            UpdateActions();
            preset.Clear();
            label.Text = item == null ? "" : item.SubItems[1].Text;
            modifiers.SelectedIndex = previousChord != null && previousChord.StartsWith("Ctrl+Alt+", StringComparison.Ordinal) ? 1 : 0;
            key.SelectedItem = previousChord == null ? null : previousChord.Substring(previousChord.LastIndexOf('+') + 1);
            editStatus.Visible = false;
            presetHint.Text = previousChord == null ? Strings.PresetHint : Strings.KeepPresetHint + "\n" + Strings.PresetHint;
            editPanel.Visible = true;
            FitRows();
            modifiers.Focus();
        }

        private void EndEdit()
        {
            string originalChord = previousChord;
            preset.Clear();
            label.Clear();
            editPanel.Visible = false;
            editing = false;
            previousChord = null;
            UpdateActions();
            FitRows();
            if (originalChord != null && edit.Enabled) edit.Focus();
            else add.Focus();
        }

        private void SaveChanges()
        {
            if (!editing)
                return;
            if (key.SelectedIndex < 0)
            {
                ShowEditError(Strings.ChooseKey, key);
                return;
            }
            string chord = modifiers.SelectedItem + "+" + key.SelectedItem;
            foreach (ListViewItem item in shortcuts.Items)
            {
                if (item.Text == chord && item.Text != previousChord)
                {
                    ShowEditError(Strings.DuplicateShortcut, key);
                    return;
                }
            }
            if (label.TextLength > 32)
            {
                ShowEditError(Strings.LabelTooLong, label);
                return;
            }
            string value = preset.Text;
            if ((previousChord == null && value.Length == 0) || value.Length > 128)
            {
                ShowEditError(Strings.PresetHint, preset);
                return;
            }
            foreach (char character in value)
            {
                if (character < ' ' || character > '~')
                {
                    ShowEditError(Strings.PresetHint, preset);
                    return;
                }
            }
            try
            {
                store.Save(previousChord, chord, label.Text, value);
            }
            catch (InvalidOperationException ex)
            {
                ShowEditError(ex.Message + "\n" + Strings.CannotSave, key);
                return;
            }
            EndEdit();
            RefreshList(chord);
        }

        private void ClearSelected()
        {
            if (!clear.Enabled)
                return;

            string chord = shortcuts.SelectedItems[0].Text;
            DialogResult result = MessageBox.Show(this,
                String.Format(Strings.ClearPrompt, chord),
                Strings.ClearTitle, MessageBoxButtons.YesNo,
                MessageBoxIcon.Question, MessageBoxDefaultButton.Button2);
            if (result != DialogResult.Yes)
                return;
            try
            {
                store.Remove(chord);
            }
            catch (InvalidOperationException)
            {
                SetStatus(listStatus, Strings.CannotClear);
                return;
            }
            RefreshList(null);
            add.Focus();
        }

        private void ShowEditError(string message, Control field)
        {
            SetStatus(editStatus, message);
            FitRows();
            field.Focus();
        }

        private static void SetStatus(Label status, string message)
        {
            status.Text = message;
            status.Visible = true;
        }
    }
}
