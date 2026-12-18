using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

class SpfRepl
{
    [StructLayout(LayoutKind.Sequential)]
    struct COORD { public short X; public short Y; }

    [StructLayout(LayoutKind.Sequential)]
    struct SMALL_RECT { public short Left, Top, Right, Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    struct CHAR_INFO { public char Ch; public ushort Attr; }

    [StructLayout(LayoutKind.Sequential)]
    struct PROCESS_INFORMATION
    {
        public IntPtr hProcess;
        public IntPtr hThread;
        public int dwProcessId;
        public int dwThreadId;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct STARTUPINFO
    {
        public int cb;
        public IntPtr lpReserved, lpDesktop, lpTitle;
        public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
        public short wShowWindow, cbReserved2;
        public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct KEY_EVENT_RECORD
    {
        public int bKeyDown;
        public ushort wRepeatCount;
        public ushort wVirtualKeyCode;
        public ushort wVirtualScanCode;
        public char UnicodeChar;
        public int dwControlKeyState;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct INPUT_RECORD
    {
        public ushort EventType;
        public ushort pad;
        public KEY_EVENT_RECORD KeyEvent;
    }

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool CreateProcess(string app, string cmdline, IntPtr pa, IntPtr ta, bool inherit,
        uint flags, IntPtr env, string cwd, ref STARTUPINFO si, out PROCESS_INFORMATION pi);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool AttachConsole(uint pid);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool FreeConsole();

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern IntPtr CreateFileW(string name, uint access, uint share, IntPtr sec, uint disp, uint flags, IntPtr tmpl);

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool WriteConsoleInputW(IntPtr h, INPUT_RECORD[] buf, uint len, out uint written);

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool ReadConsoleOutputW(IntPtr h, [Out] CHAR_INFO[] buf, COORD size, COORD coord, ref SMALL_RECT region);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool GetConsoleScreenBufferInfo(IntPtr h, IntPtr info);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool GetConsoleMode(IntPtr h, out uint mode);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool SetConsoleMode(IntPtr h, uint mode);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool GetNumberOfConsoleInputEvents(IntPtr h, out uint n);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool SetConsoleCP(uint cp);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool SetConsoleOutputCP(uint cp);

    [DllImport("kernel32.dll")]
    static extern bool CloseHandle(IntPtr h);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern short VkKeyScanW(char ch);

    [DllImport("user32.dll")]
    static extern uint MapVirtualKeyW(uint code, uint type);

    const uint CREATE_NEW_CONSOLE = 0x00000010;
    const uint CREATE_UNICODE_ENVIRONMENT = 0x00000400;

    static string g_exe;

    static INPUT_RECORD MakeKey(char ch, int down)
    {
        ushort vk = 0, scan = 0;
        int state = 0;
        if (ch == '\r') { vk = 0x0D; scan = 0x1C; }
        else
        {
            short v = VkKeyScanW(ch);
            if (v != -1)
            {
                vk = (ushort)(v & 0xFF);
                int shift = (v >> 8) & 0xFF;
                if ((shift & 1) != 0) state |= 0x0010;
                if ((shift & 2) != 0) state |= 0x0008;
                scan = (ushort)MapVirtualKeyW(vk, 0);
            }
        }
        var r = new INPUT_RECORD();
        r.EventType = 1;
        r.pad = 0;
        r.KeyEvent.bKeyDown = down;
        r.KeyEvent.wRepeatCount = 1;
        r.KeyEvent.wVirtualKeyCode = vk;
        r.KeyEvent.wVirtualScanCode = scan;
        r.KeyEvent.UnicodeChar = ch;
        r.KeyEvent.dwControlKeyState = state;
        return r;
    }

    static bool OpenConsole(uint pid, out IntPtr conin, out IntPtr conout)
    {
        conin = IntPtr.Zero;
        conout = IntPtr.Zero;
        FreeConsole();
        if (!AttachConsole(pid)) return false;
        conin = CreateFileW("CONIN$", 0xC0000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
        conout = CreateFileW("CONOUT$", 0xC0000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
        return conin != IntPtr.Zero && conin != (IntPtr)(-1);
    }

    static string ReadScreen(IntPtr conout, int w, int h)
    {
        var size = new COORD();
        size.X = (short)w; size.Y = (short)h;
        var origin = new COORD();
        origin.X = 0; origin.Y = 0;
        var region = new SMALL_RECT();
        region.Left = 0; region.Top = 0; region.Right = (short)(w - 1); region.Bottom = (short)(h - 1);
        var buf = new CHAR_INFO[w * h];
        if (!ReadConsoleOutputW(conout, buf, size, origin, ref region)) return null;
        var sb = new StringBuilder();
        for (int y = 0; y < h; y++)
        {
            for (int x = 0; x < w; x++) sb.Append(buf[y * w + x].Ch);
            sb.Append('\n');
        }
        return sb.ToString();
    }

    static int Main(string[] args)
    {
        if (args.Length < 1)
        {
            Console.Error.WriteLine("usage: spf-repl.exe <file.f>");
            return 2;
        }

        g_exe = Environment.GetEnvironmentVariable("SPF_EXE");
        if (string.IsNullOrEmpty(g_exe)) g_exe = @"F:\spf429\devel\~stenoforth2-1\bin\spf486.exe";
        if (args.Length > 1 && !string.IsNullOrEmpty(args[1])) g_exe = args[1];

        string file = Path.GetFullPath(args[0]);
        string workdir = args.Length > 2 && !string.IsNullOrEmpty(args[2]) ? args[2] : Path.GetDirectoryName(g_exe);
        bool keepWindow = args.Length > 3 && args[3] == "keep";

        var si = new STARTUPINFO();
        si.cb = Marshal.SizeOf(typeof(STARTUPINFO));
        PROCESS_INFORMATION pi;
        string cmdline;
        string appName;
        if (keepWindow)
        {
            appName = null;
            cmdline = "cmd.exe /d /k \"\"" + g_exe + "\"\"";
        }
        else
        {
            appName = g_exe;
            cmdline = "\"" + g_exe + "\"";
        }
        bool ok = CreateProcess(appName, cmdline, IntPtr.Zero, IntPtr.Zero, false,
            CREATE_NEW_CONSOLE | CREATE_UNICODE_ENVIRONMENT, IntPtr.Zero, workdir,
            ref si, out pi);
        if (!ok)
        {
            Console.Error.WriteLine("CreateProcess failed: " + Marshal.GetLastWin32Error());
            return 3;
        }
        CloseHandle(pi.hThread);
        CloseHandle(pi.hProcess);

        IntPtr conin = IntPtr.Zero, conout = IntPtr.Zero;
        string screen = null;
        bool ready = false;
        for (int i = 0; i < 40 && !ready; i++)
        {
            Thread.Sleep(150);
            if (!OpenConsole((uint)pi.dwProcessId, out conin, out conout)) continue;
            IntPtr info = Marshal.AllocHGlobal(64);
            int bottom = 32;
            if (GetConsoleScreenBufferInfo(conout, info)) bottom = Marshal.ReadInt16(info, 16) + 1;
            Marshal.FreeHGlobal(info);
            if (bottom < 10) bottom = 10;
            screen = ReadScreen(conout, 120, bottom);
            if (screen != null && screen.Contains("Version")) ready = true;
        }
        if (!ready)
        {
            FreeConsole();
            Console.Error.WriteLine("SP-Forth does not answer");
            return 4;
        }

        if (Environment.GetEnvironmentVariable("SPF_REPL_CP") != "0")
        {
            SetConsoleCP(65001);
            SetConsoleOutputCP(65001);
        }

        uint oldMode = 0;
        bool modeKnown = GetConsoleMode(conin, out oldMode);
        if (modeKnown) SetConsoleMode(conin, oldMode & ~0x0004u);

        string text = "S\" " + file + "\" INCLUDED\r";
        var list = new INPUT_RECORD[text.Length * 2];
        int n = 0;
        foreach (char ch in text)
        {
            list[n++] = MakeKey(ch, 1);
            list[n++] = MakeKey(ch, 0);
        }
        uint written;
        WriteConsoleInputW(conin, list, (uint)n, out written);

        for (int i = 0; i < 80; i++)
        {
            uint pending;
            if (GetNumberOfConsoleInputEvents(conin, out pending) && pending == 0) break;
            Thread.Sleep(50);
        }
        Thread.Sleep(200);
        if (modeKnown) SetConsoleMode(conin, oldMode);
        FreeConsole();

        Console.WriteLine("sent " + written + " events to pid " + pi.dwProcessId);
        return 0;
    }
}
