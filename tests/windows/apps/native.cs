// The calls of Windows that Windows Forms does not offer.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

public static class Native
{
    [StructLayout(LayoutKind.Sequential)]
    public struct Edges { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)]
    struct Bar { public int Size, Mask, Min, Max, Page, Position, Track; }
    [StructLayout(LayoutKind.Sequential)]
    struct Combo { public int Size; public Edges Item, Button; public int State; public IntPtr Whole, Edit, List; }

    [StructLayout(LayoutKind.Sequential)]
    public struct Mail { public IntPtr Window; public int Message; public IntPtr W, L; public int Time, X, Y; }

    public delegate bool Visit(IntPtr window, IntPtr more);
    public delegate void Told(IntPtr hook, int what, IntPtr window, int thing, int child, int thread, int time);
    delegate IntPtr Hooked(int code, IntPtr w, IntPtr l);

    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr window);
    [DllImport("user32.dll")] static extern bool AttachThreadInput(int one, int other, bool on);
    [DllImport("kernel32.dll")] static extern int GetCurrentThreadId();
    [DllImport("kernel32.dll")] static extern int GetCurrentProcessId();
    [DllImport("user32.dll")] static extern int GetWindowThreadProcessId(IntPtr window, out int process);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr window);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr window, int how);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr window, out Edges edges);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int width, int height, int flags);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr window, ref Point at);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr window, StringBuilder text, int most);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr window, StringBuilder text, int most);
    [DllImport("user32.dll", EntryPoint = "GetWindowLongW")] static extern int GetWindowLong(IntPtr window, int what);
    [DllImport("user32.dll")] static extern bool EnumWindows(Visit visit, IntPtr more);
    [DllImport("user32.dll")] static extern bool EnumThreadWindows(int thread, Visit visit, IntPtr more);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr window, Visit visit, IntPtr more);
    [DllImport("user32.dll")] static extern bool GetScrollInfo(IntPtr window, int which, ref Bar bar);
    [DllImport("user32.dll")] static extern bool GetComboBoxInfo(IntPtr window, ref Combo combo);
    [DllImport("user32.dll")] public static extern short GetKeyState(int key);
    [DllImport("user32.dll")] static extern bool GetKeyboardState(byte[] keys);
    [DllImport("user32.dll")] static extern IntPtr GetKeyboardLayout(int thread);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr LoadKeyboardLayoutW(string name, int flags);
    [DllImport("user32.dll")] static extern IntPtr ActivateKeyboardLayout(IntPtr layout, int flags);
    [DllImport("user32.dll")] static extern bool PeekMessageW(out Mail mail, IntPtr window, int from, int to, int how);
    [DllImport("user32.dll")] static extern bool TranslateMessage(ref Mail mail);
    [DllImport("user32.dll")] static extern IntPtr DispatchMessageW(ref Mail mail);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int ToUnicodeEx(int key, int scan, byte[] keys, StringBuilder text, int most, int flags, IntPtr layout);
    [DllImport("user32.dll")] static extern bool GetCurrentInputMessageSource(int[] source);
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr window, int message, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern IntPtr SetWinEventHook(int from, int to, IntPtr module, Told told, int process, int thread, int flags);
    [DllImport("user32.dll")] static extern IntPtr SetWindowsHookExW(int kind, Hooked hooked, IntPtr module, int thread);
    [DllImport("user32.dll")] static extern bool UnhookWindowsHookEx(IntPtr hook);
    [DllImport("user32.dll")] static extern IntPtr CallNextHookEx(IntPtr hook, int code, IntPtr w, IntPtr l);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr window, int what, out Edges edges, int size);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr window, int what, out int value, int size);

    // Windows

    /// Left, top, width and height of what a person sees. A frame of Windows has edges around it that nobody sees.
    public static int[] Frame(IntPtr window)
    {
        Edges r;
        if (DwmGetWindowAttribute(window, 9, out r, 16) != 0 || r.Right <= r.Left) GetWindowRect(window, out r);
        return new[] { r.Left, r.Top, r.Right - r.Left, r.Bottom - r.Top };
    }

    /// How much larger the window is than its visible frame.
    public static Size Around(IntPtr window)
    {
        Edges r;
        GetWindowRect(window, out r);
        int[] seen = Frame(window);
        return new Size(r.Right - r.Left - seen[2], r.Bottom - r.Top - seen[3]);
    }

    /// Gives a window its visible frame, and leaves the front alone. A width of 0 keeps the size.
    public static void Fit(IntPtr window, int x, int y, int width, int height)
    {
        for (int tries = 0; tries < 10; tries++)
        {
            int[] seen = Frame(window);
            if (seen[0] == x && seen[1] == y && (width == 0 || seen[2] == width && seen[3] == height)) return;
            Edges r;
            GetWindowRect(window, out r);
            Size more = Around(window);
            SetWindowPos(window, IntPtr.Zero, x - seen[0] + r.Left, y - seen[1] + r.Top, width + more.Width, height + more.Height, (width == 0 ? 1 : 0) | 0x14);
            Thread.Sleep(tries * 10);
        }
    }

    /// Puts a window over all others without the keyboard. Windows lets a program in the background do that only by this detour.
    public static void Raise(IntPtr window)
    {
        SetWindowPos(window, new IntPtr(-1), 0, 0, 0, 0, 0x13);
        SetWindowPos(window, new IntPtr(-2), 0, 0, 0, 0, 0x13);
    }

    /// Takes the front as the app of a person has it. Windows refuses that to a program that the person did not start by hand, and then
    /// the thread joins the one in front.
    public static void Front(IntPtr window)
    {
        SetForegroundWindow(window);
        IntPtr before = GetForegroundWindow();
        if (before == window) return;
        int process, other = GetWindowThreadProcessId(before, out process), own = GetCurrentThreadId();
        if (other == 0 || !AttachThreadInput(own, other, true)) return;
        BringWindowToTop(window);
        SetForegroundWindow(window);
        AttachThreadInput(own, other, false);
    }

    /// Runs `work` while no window of this thread can become the active one.
    public static void Still(Action work)
    {
        Hooked refuse = delegate(int code, IntPtr w, IntPtr l) { return code == 5 ? new IntPtr(1) : CallNextHookEx(IntPtr.Zero, code, w, l); };
        IntPtr hook = SetWindowsHookExW(5, refuse, IntPtr.Zero, GetCurrentThreadId());
        try { work(); }
        finally { UnhookWindowsHookEx(hook); GC.KeepAlive(refuse); }
    }

    public static int Process(IntPtr window)
    {
        int process = 0;
        if (window != IntPtr.Zero) GetWindowThreadProcessId(window, out process);
        return process;
    }

    public static bool Ours(IntPtr window) { return Process(window) == GetCurrentProcessId(); }

    public static string Title(IntPtr window)
    {
        var text = new StringBuilder(1024);
        GetWindowTextW(window, text, text.Capacity);
        return text.ToString();
    }

    /// The dialogs of Windows itself that this thread shows.
    public static List<IntPtr> Dialogs()
    {
        var found = new List<IntPtr>();
        var name = new StringBuilder(64);
        EnumThreadWindows(GetCurrentThreadId(), delegate(IntPtr window, IntPtr more)
        {
            if (IsWindowVisible(window) && GetClassNameW(window, name, name.Capacity) > 0 && name.ToString() == "#32770") found.Add(window);
            return true;
        }, IntPtr.Zero);
        return found;
    }

    public static List<IntPtr> Inside(IntPtr window)
    {
        var found = new List<IntPtr>();
        EnumChildWindows(window, delegate(IntPtr child, IntPtr more) { found.Add(child); return true; }, IntPtr.Zero);
        return found;
    }

    /// The front window among the normal ones. A palette, the task bar and the cursor of an agent ask for a place above all others, and
    /// they lie there whoever works.
    public static IntPtr Top()
    {
        IntPtr top = IntPtr.Zero, front = GetForegroundWindow();
        var name = new StringBuilder(64);
        EnumWindows(delegate(IntPtr window, IntPtr more)
        {
            int hidden;
            if (!IsWindowVisible(window) || IsIconic(window) || DwmGetWindowAttribute(window, 14, out hidden, 4) == 0 && hidden != 0) return true;
            // 8 is WS_EX_TOPMOST, 0x20 is WS_EX_TRANSPARENT.
            if (window != front && (GetWindowLong(window, -20) & 0x28) != 0) return true;
            int[] seen = Frame(window);
            GetClassNameW(window, name, name.Capacity);
            if (seen[2] <= 0 || seen[3] <= 0 || name.ToString() == "Progman" || name.ToString() == "WorkerW") return true;
            top = window;
            return false;
        }, IntPtr.Zero);
        return top;
    }

    /// Calls `then` in this thread after each change of the front window. Keep the returned object as long as you want to hear.
    public static object OnFront(Action then)
    {
        Told told = delegate { then(); };
        SetWinEventHook(3, 3, IntPtr.Zero, told, 0, 0, 0);
        return told;
    }

    // Controls

    /// The position of a scroll bar: 0 is the one below, 1 the one at the side.
    public static int Scrolled(IntPtr window, int which)
    {
        var bar = new Bar { Size = Marshal.SizeOf(typeof(Bar)), Mask = 4 };
        return GetScrollInfo(window, which, ref bar) ? bar.Position : 0;
    }

    /// The list that a combo box opens. It is a window of its own.
    public static IntPtr ListOf(IntPtr combo)
    {
        var about = new Combo { Size = Marshal.SizeOf(typeof(Combo)) };
        return GetComboBoxInfo(combo, ref about) ? about.List : IntPtr.Zero;
    }

    // Input

    /// Gives this app a keyboard layout, such as 00000407 for German. The layouts of the other apps stay. False when Windows has none with
    /// this name.
    public static bool Layout(string name)
    {
        // 0x80 is KLF_NOTELLSHELL, and 0x100 is KLF_SETFORPROCESS.
        IntPtr layout = LoadKeyboardLayoutW(name, 0x80);
        if (layout == IntPtr.Zero) return false;
        ActivateKeyboardLayout(layout, 0x100);
        return GetKeyboardLayout(0) == layout;
    }

    /// Reads all keys that wait behind this one, and only then turns each of them into its characters.
    public static void Gulp(Message first)
    {
        var all = new List<Mail> { new Mail { Window = first.HWnd, Message = first.Msg, W = first.WParam, L = first.LParam } };
        Mail next;
        while (PeekMessageW(out next, IntPtr.Zero, 0x100, 0x109, 1)) all.Add(next);
        foreach (Mail one in all)
        {
            Mail mail = one;
            TranslateMessage(ref mail);
            DispatchMessageW(ref mail);
        }
    }

    /// The text of a key with Shift, and without Control and Alt, or null.
    public static string Letter(int key, int scan)
    {
        var keys = new byte[256];
        GetKeyboardState(keys);
        // Both together are AltGr, which belongs to the letter.
        if ((keys[17] & 128) == 0 || (keys[18] & 128) == 0) foreach (int one in new[] { 17, 18, 162, 163, 164, 165 }) keys[one] = 0;
        var text = new StringBuilder(8);
        // Bit 2 leaves a waiting accent alone.
        int length = ToUnicodeEx(key, scan, keys, text, text.Capacity, 4, GetKeyboardLayout(0));
        return length > 0 ? text.ToString(0, Math.Min(length, text.Length)) : null;
    }

    /// The kind of the device and the origin of the message at work. Windows knows neither for a message that a program posted.
    public static void Source(out string device, out string origin)
    {
        var source = new int[2];
        GetCurrentInputMessageSource(source);
        device = source[0] == 1 ? "keyboard" : source[0] == 2 ? "mouse" : source[0] == 4 ? "touch" : source[0] == 8 ? "pen" : source[0] == 16 ? "touchpad" : null;
        origin = source[1] == 1 ? "hardware" : source[1] == 2 ? "injected" : source[1] == 4 ? "system" : null;
    }

    /// Shift, Control and Alt from Windows Forms. The Windows key stands where Command stands on macOS.
    public static List<string> Modifiers()
    {
        Keys keys = Control.ModifierKeys;
        var held = new List<string>();
        if (GetKeyState(91) < 0 || GetKeyState(92) < 0) held.Add("command");
        if ((keys & Keys.Shift) != 0) held.Add("shift");
        if ((keys & Keys.Alt) != 0) held.Add("option");
        if ((keys & Keys.Control) != 0) held.Add("control");
        if ((GetKeyState(20) & 1) != 0) held.Add("capsLock");
        return held;
    }
}
