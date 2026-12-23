using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

namespace Companion
{
    // Only called for our child process or a verified child of the previous
    // Companion launcher. No pid files, device input or adb server shutdown.
    public sealed class MirrorRecovery
    {
        delegate bool EnumCallback(IntPtr window,IntPtr data);
        [DllImport("user32.dll")] static extern bool EnumWindows(EnumCallback cb,IntPtr data);
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr window,out uint pid);
        [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr window,StringBuilder name,int count);
        [DllImport("user32.dll")] static extern bool IsIconic(IntPtr window);
        [DllImport("user32.dll")] static extern bool IsWindow(IntPtr window);
        [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr window);
        [DllImport("user32.dll")] static extern bool IsHungAppWindow(IntPtr window);
        [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] static extern bool PostMessage(IntPtr window,uint msg,IntPtr w,IntPtr l);
        [DllImport("user32.dll",SetLastError=true)] static extern IntPtr SendMessageTimeout(
            IntPtr hwnd,uint msg,IntPtr w,IntPtr l,uint flags,uint ms,out IntPtr result);
        [DllImport("iphlpapi.dll")] static extern uint GetExtendedTcpTable(
            IntPtr table,ref int size,bool sort,int family,int kind,uint reserved);

        // TCP_TABLE_OWNER_PID_ALL. Both native row layouts end in a DWORD pid.
        // Even a listener or a connection in shutdown means "leave it alone".
        internal static bool NoTcp(int pid,int family)
        {
            const int All=5;
            int size=0;
            if (GetExtendedTcpTable(IntPtr.Zero,ref size,false,family,All,0)!=122 ||
                size<4 || size>64*1024*1024) return false;
            int capacity=size;
            IntPtr buffer=Marshal.AllocHGlobal(capacity);
            try {
                if (GetExtendedTcpTable(buffer,ref size,false,family,All,0)!=0 ||
                    size<4 || size>capacity) return false;
                int rows=Marshal.ReadInt32(buffer);
                int stride=family==2 ? 24 : 56;
                if (rows<0 || rows>(size-4)/stride) return false;
                for (int i=0;i<rows;i++)
                    if (Marshal.ReadInt32(buffer,4+i*stride+stride-4)==pid) return false;
                return true;
            } finally { Marshal.FreeHGlobal(buffer); }
        }

        static bool HiddenHung(IntPtr window,int pid)
        {
            uint owner;
            return window!=IntPtr.Zero && GetWindowThreadProcessId(window,out owner)!=0 &&
                   owner==pid && !IsIconic(window) && !IsWindowVisible(window) &&
                   GetForegroundWindow()!=window && IsHungAppWindow(window);
        }

        readonly Process mirror;
        readonly string path;
        IntPtr previous;

        public MirrorRecovery(Process mirror,string path)
        {
            this.mirror=mirror;
            this.path=path;
        }

        // Only the original launcher can establish this history. A launcher
        // finding a process with no window at all has no evidence of a mirror.
        public void Observe(IntPtr window)
        {
            if (window==IntPtr.Zero || previous==window || mirror.HasExited) return;
            uint pid;
            var name=new StringBuilder(128);
            if (GetWindowThreadProcessId(window,out pid)!=0 && pid==mirror.Id &&
                GetClassName(window,name,name.Capacity)>0 && name.ToString()=="SDL_app")
                previous=window;
        }
        public bool RecoverOwned()
        {
            return Recover(mirror,path,previous);
        }
        static IntPtr Candidate(Process child,IntPtr lost)
        {
            if (child.HasExited) return IntPtr.Zero;
            int pid=child.Id;
            var found=IntPtr.Zero;
            bool completed=EnumWindows(delegate(IntPtr h,IntPtr unused) {
                uint owner;
                if (GetWindowThreadProcessId(h,out owner)==0 || owner!=pid) return true;
                if (IsWindowVisible(h) || IsIconic(h)) return false;
                var name=new StringBuilder(128);
                if (GetClassName(h,name,name.Capacity)==0) return false;
                if (name.ToString()=="SDL_app") {
                    if (found!=IntPtr.Zero) return false;
                    found=h;
                }
                return true;
            },IntPtr.Zero);
            if (!completed) return IntPtr.Zero;
            if (lost!=IntPtr.Zero) {
                if (found!=IntPtr.Zero || IsWindow(lost) || !NoTcp(pid,2) || !NoTcp(pid,23) ||
                    child.HasExited) return IntPtr.Zero;
                return lost;
            }
            if (!HiddenHung(found,pid)) return IntPtr.Zero;
            IntPtr reply;
            // Require a real WM_NULL timeout, not just a cached "not responding".
            if (SendMessageTimeout(found,0,IntPtr.Zero,IntPtr.Zero,0x21,250,out reply)!=IntPtr.Zero ||
                Marshal.GetLastWin32Error()!=1460) return IntPtr.Zero;
            if (!NoTcp(pid,2) || !NoTcp(pid,23) || child.HasExited || !HiddenHung(found,pid))
                return IntPtr.Zero;
            return found;
        }

        public static bool TryRecover(Process child,string expectedPath)
        {
            return Recover(child,expectedPath,IntPtr.Zero);
        }

        static bool Recover(Process child,string expectedPath,IntPtr previous)
        {
            try {
                // Hold the process handle across all probes. A recycled pid must
                // never be resolved to a different process for termination.
                if (child==null || child.HasExited || child.Handle==IntPtr.Zero ||
                    !String.Equals(Path.GetFileName(expectedPath),"scrcpy.exe",StringComparison.OrdinalIgnoreCase) ||
                    !String.Equals(child.MainModule.FileName,expectedPath,StringComparison.OrdinalIgnoreCase) ||
                    (DateTime.UtcNow-child.StartTime.ToUniversalTime()).TotalSeconds<12) return false;
                IntPtr lost=previous!=IntPtr.Zero && !IsWindow(previous) ? previous : IntPtr.Zero;
                IntPtr target=Candidate(child,lost);
                if (target==IntPtr.Zero) return false;
                using (var gate=new Mutex(false,@"Local\ScrcpyCompanionCleanup-"+child.Id)) {
                    try { if (!gate.WaitOne(5500)) return false; }
                    catch (AbandonedMutexException) {}
                    try {
                        if (child.WaitForExit(lost==IntPtr.Zero ? 1800 : 4000)) return true;
                        if (Candidate(child,lost)!=target) return false;
                        // Never send a message to a destroyed (possibly reused) handle.
                        if (lost==IntPtr.Zero && !PostMessage(target,0x10,IntPtr.Zero,IntPtr.Zero)) return false;
                        if (child.WaitForExit(lost==IntPtr.Zero ? 1600 : 4000)) return true;
                        if (Candidate(child,lost)!=target || child.HasExited) return false;
                        child.Kill();
                        return child.WaitForExit(2500);
                    } finally { gate.ReleaseMutex(); }
                }
            } catch (InvalidOperationException) { return false; }
              catch (Win32Exception) { return false; }
              catch (UnauthorizedAccessException) { return false; }
              catch (EntryPointNotFoundException) { return false; }
              catch (DllNotFoundException) { return false; }
        }
    }
}
