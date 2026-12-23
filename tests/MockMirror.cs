// Offline helper only. No Android devices, desktop input or visible windows.
using System;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

static class MockMirror
{
    delegate IntPtr Proc(IntPtr w,uint m,IntPtr a,IntPtr b);
    static readonly Proc handler=DefWindowProc;
    [StructLayout(LayoutKind.Sequential,CharSet=CharSet.Unicode)]
    struct WindowClass {
        public uint style;
        public Proc procedure;
        public int classExtra,windowExtra;
        public IntPtr instance,icon,cursor,brush;
        public string menu,name;
    }
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern IntPtr DefWindowProc(IntPtr w,uint m,IntPtr a,IntPtr b);
    [DllImport("kernel32.dll",CharSet=CharSet.Unicode)] static extern IntPtr GetModuleHandle(string module);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern ushort RegisterClass(ref WindowClass c);
    [DllImport("user32.dll")] static extern bool DestroyWindow(IntPtr window);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern IntPtr CreateWindowEx(
        int ex,string cls,string title,uint style,int x,int y,int width,int height,IntPtr parent,IntPtr menu,IntPtr instance,IntPtr data);

    [STAThread] static int Main(string[] args)
    {
        string mode=args[0],dir=AppDomain.CurrentDomain.BaseDirectory;
        var wc=new WindowClass { instance=GetModuleHandle(null), procedure=handler, name="SDL_app" };
        if (RegisterClass(ref wc)==0) return 1;
        var window=CreateWindowEx(0,wc.name,"Fixture",0,0,0,80,80,IntPtr.Zero,IntPtr.Zero,wc.instance,IntPtr.Zero);
        if (window==IntPtr.Zero) return 2;
        TcpListener tcp=null;
        if (mode=="socket" || mode=="socket6") {
            tcp=new TcpListener(mode=="socket" ? IPAddress.Loopback : IPAddress.IPv6Loopback,0);
            tcp.Start();
        }
        Application.DoEvents();
        File.WriteAllText(dir+mode+".ready",window.ToString());
        // All fixtures self-expire even if a test runner is interrupted.
        var limit=System.Diagnostics.Stopwatch.StartNew();
        while(limit.ElapsedMilliseconds<65000) {
            if (mode=="vanished" && window!=IntPtr.Zero && File.Exists(dir+"destroy.fixture")) {
                if (!DestroyWindow(window)) return 3;
                window=IntPtr.Zero;
                File.WriteAllText(dir+"destroyed.fixture","yes");
            }
            if (mode=="healthy" || File.Exists(dir+mode+".respond")) Application.DoEvents();
            Thread.Sleep(25);
        }
        GC.KeepAlive(tcp);
        return 0;
    }
}
