using System;
using System.IO;
using System.Linq;
using System.Text;
using System.Reflection;
using System.Windows.Forms;

namespace Companion {
    public static class ShortcutTests {
        static T Field<T>(Control editor, string name) where T:Control {
            return (T)editor.Controls.Find(name,true).Single();
        }
        static void Click(Control editor, string name) {
            typeof(Button).GetMethod("OnClick", BindingFlags.Instance|BindingFlags.NonPublic)
                .Invoke(Field<Button>(editor,name), new object[]{EventArgs.Empty});
        }
        static void Check(bool ok, string message) {
            if (!ok) throw new Exception("FAIL " + message);
            Console.WriteLine("PASS " + message);
        }
        static void Reject(Action action, string message) {
            try { action(); } catch (InvalidOperationException) { Check(true, message); return; }
            Check(false, message);
        }
        public static void Run(string dir) {
            const string old = "Ctrl+Shift+X", next = "Ctrl+Alt+F2", extra = "Ctrl+Shift+9";
            var s = new ShortcutStore(dir);
            var original=File.ReadAllBytes(Path.Combine(dir,"X.dpapi"));
            Check(s.List().Single().Chord == old && s.Command(old) == "input keyevent 7 8 16", "old Windows PowerShell DPAPI numeric preset");
            s.Save(old, next, "phone", "");
            Check(!File.Exists(Path.Combine(dir,"X.dpapi")) && s.List().Single().Chord == next && s.Command(next) == "input keyevent 7 8 16", "remap without retyping or reviving old binding");
            Reject(delegate {s.Command(old);}, "stale chord disabled");
            s.Save(null,extra,"sample"," Safe'A;%s$&! ");
            Check(s.Command(extra) == "input text ' Safe'\\''A;%' && input text 's$&! '", "quoted text, literal percent-s, spaces and punctuation");
            var files = Directory.GetFiles(dir);
            var raw = File.ReadAllBytes(files.Single());
            Check(!Encoding.Unicode.GetString(raw).Contains("Safe") && !Encoding.ASCII.GetString(raw).Contains("Safe"), "no plaintext value in storage");
            Reject(delegate {s.Save(null,next,"","123");}, "duplicate chord");
            Reject(delegate {s.Save(next,extra,"","abc");}, "edit collision");
            Reject(delegate {s.Save(null,"Ctrl+Alt+F10","","1");}, "reserved marker chord");
            Reject(delegate {s.Save(null,"Ctrl+Alt+F12","","1");}, "reserved debugger chord");
            Reject(delegate {s.Save(null,"A","","1");}, "bare key");
            Reject(delegate {s.Save(null,"Ctrl+Shift+W","","");}, "empty new preset");
            Reject(delegate {s.Save(null,"Ctrl+Shift+W","","a\nb");}, "command line break");
            Reject(delegate {s.Save(null,"Ctrl+Shift+W","","\u4e2d");}, "unsupported input");
            Reject(delegate {s.Save(null,"Ctrl+Shift+W","",new string('a',129));}, "length limit");
            Reject(delegate {s.Save(null,"Ctrl+Shift+W",new string('n',33),"x");}, "label limit");
            s.Save(extra, extra, "new", "Ab9!");
            var other = new ShortcutStore(dir);
            Check(other.List().Length == 2 && other.Command(extra) == "input text 'Ab9!'","reopen and replace");
            s.Remove(extra);
            Reject(delegate {other.Save(extra,extra,"changed","");}, "reject stale editor");
            Check(s.List().Length == 1 && s.Command(next) == "input keyevent 7 8 16","delete only one preset");
            var broken=File.ReadAllBytes(files[0]);
            broken[broken.Length-1] ^= 1;
            File.WriteAllBytes(files[0],broken);
            Reject(delegate {s.List();}, "tampered file fails closed");
            s.Clear();
            Check(s.List().Length == 0 && Directory.GetFiles(dir).Length == 0,"clear and reset");
            Check(ShortcutSession.SameDevice("List of devices attached\r\nA\tdevice\r\n\r\n","A","A"),"one authorized USB device");
            Check(!ShortcutSession.SameDevice("A\tdevice\nB\toffline","A","A") &&
                  !ShortcutSession.SameDevice("A\tdevice","B","A") &&
                  !ShortcutSession.SameDevice("B\tdevice","B","A") &&
                  !ShortcutSession.SameDevice("A\tunauthorized","A","A"),"reject multiple, changed and unauthorized devices");
            var gate=new ReleaseGate();
            gate.Press(old,0);
            Check(gate.Tick(true,true,100)==null && gate.Tick(true,false,200)==null &&
                  gate.Tick(true,false,500)==old && gate.Tick(true,false,800)==null,"one delivery after release");
            gate.Press(next,1000);
            gate.Tick(false,false,1100);
            Check(gate.Tick(true,false,1500)==null,"focus loss cancels");
            gate.Press(old,2000); gate.Press(next,2010);
            gate.Tick(true,false,2020);
            Check(gate.Tick(true,false,2500)==null,"overlapping chords cancel");
            gate.Press(old,3000); gate.Tick(true,false,3050); gate.Tick(true,true,3060);
            Check(gate.Tick(true,false,3600)==null,"new input during release cancels");
            gate.Press(old,4000);
            gate.Tick(true,false,4050,123);
            Check(gate.Tick(true,false,4300,124)==null,"intervening Tab or click during settle cancels");
            using (var form=new ShortcutEditor(s)) {
                Click(form,"add");
                var preset=Field<TextBox>(form,"preset");
                var key=Field<ComboBox>(form,"key");
                Check(preset.UseSystemPasswordChar && !preset.ShortcutsEnabled && form.AcceptButton==null,"masked editor with no Enter default");
                Field<ComboBox>(form,"modifiers").SelectedItem="Ctrl+Alt";
                Check(!key.Items.Contains("F10"),"marker combination excluded");
                key.SelectedItem="F2";
                preset.Text="  Test  ";
                Click(form,"save");
                Check(preset.Text=="" && s.Command(next)=="input text '  Test  '","editor saves literal spaces and clears field");
                var list=Field<ListView>(form,"shortcuts");
                var handle=list.Handle;
                list.Items[0].Selected=true;
                Click(form,"edit");
                Check(preset.Text=="" && key.Text=="F2","never reveal stored value");
                key.SelectedItem="B";
                Click(form,"save");
                Check(s.Command("Ctrl+Alt+B")=="input text '  Test  '","editor remap keeps old value");
                Click(form,"add");
                preset.Text="discard";
                Click(form,"cancelEdit");
                Check(preset.Text=="" && s.List().Length==1,"cancel discards unsaved text");
            }
            var stub=Path.Combine(Path.GetDirectoryName(dir),"fake-adb.exe");
            var received=Path.Combine(Path.GetDirectoryName(dir),"stdin.fixture");
            ShortcutSession.Send(stub,"A","81",s,"Ctrl+Alt+B",delegate {return true;});
            Check(File.ReadAllText(received)=="input text '  Test  '\n","synthetic ADB accepts a single stdin command without Enter");
            File.Delete(received);
            Reject(delegate {ShortcutSession.Send(stub,"A","82",s,"Ctrl+Alt+B",delegate {return true;});},"reject different USB transport");
            int checks=0;
            ShortcutSession.Send(stub,"A","81",s,"Ctrl+Alt+B",delegate {return ++checks<4;});
            Check(!File.Exists(received) || File.ReadAllText(received)=="","last focus guard blocks outgoing text");
            s.Clear();
            var x=Path.Combine(dir,"X.dpapi");
            var z=Path.Combine(dir,"Z.dpapi");
            File.WriteAllBytes(x,original);
            File.WriteAllText(z,"bad");
            Check(s.List().Length==2 && s.Command(old)=="input keyevent 7 8 16","corrupt legacy entry leaves valid key usable");
            Reject(delegate {s.Command("Ctrl+Shift+Z");},"unreadable legacy binding disabled");
            using (File.Open(x,FileMode.Open,FileAccess.Read,FileShare.Read)) {
                s.Remove("Ctrl+Shift+Z");
                Check(s.CleanupPending && s.List().Length==1,"locked legacy cleanup does not roll back commit");
            }
            s.Save(old,next,"","");
            Check(!s.CleanupPending && !File.Exists(x),"retry retiring obsolete legacy configuration");
            s.Clear();
        }
    }
}
