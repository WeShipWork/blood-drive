// Cover for Windows: stands for the person's own app. It sits in front, holds the keyboard, and writes down every loss of focus,
// every key, every move of the pointer and every change of the front window.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Reflection;
using System.Runtime.Versioning;
using System.Threading;
using System.Windows.Forms;

[assembly: AssemblyTitle("Cover")]
[assembly: AssemblyProduct("Cover")]
[assembly: AssemblyVersion("1.0.0.0")]
// Without this, Windows Forms gives its controls the UI Automation of 2010.
[assembly: TargetFramework(".NETFramework,Version=v4.8")]

/// A window without a title and without a bar, as a tip beside the pointer is one. No list of windows names it, and a picture of the
/// screen shows it.
sealed class Tip : Form
{
    public Tip(int left, int top)
    {
        FormBorderStyle = FormBorderStyle.None;
        ShowInTaskbar = false;
        AutoScaleMode = AutoScaleMode.None;
        StartPosition = FormStartPosition.Manual;
        Bounds = new Rectangle(left, top, 120, 40);
        BackColor = ColorTranslator.FromHtml("#ffe680");
    }

    protected override bool ShowWithoutActivation { get { return true; } }
}

sealed class Cover : Form
{
    readonly Log log;
    readonly Kit kit;
    readonly bool quiet;
    readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer { Interval = 20 };
    readonly Dictionary<string, string> last = new Dictionary<string, string>();

    Cover(Flags set)
    {
        Text = set.Word("title");
        quiet = set.Has("quiet");
        log = new Log(set.Word("log"), Text);
        kit = new Kit(log);
        int[] at = set.Pair("at"), size = set.Pair("size");
        AutoScaleMode = AutoScaleMode.None;
        StartPosition = FormStartPosition.Manual;
        Bounds = new Rectangle(at[0], at[1], size[0], size[1]);
        TextBox text = kit.Name(new TextBox { Multiline = true, AcceptsReturn = true, AcceptsTab = true, MaxLength = 0, ScrollBars = ScrollBars.Vertical, Dock = DockStyle.Fill, BorderStyle = BorderStyle.None, BackColor = ColorTranslator.FromHtml("#d9e6ff"), ForeColor = Color.Black, Font = new Font("Segoe UI", 12, GraphicsUnit.Pixel) }, "cover-text", "Cover text");
        kit.Watched(text, delegate { return Kit.Seen(text); });
        Controls.Add(text);
        int[] tip = set.Pair("tip");
        kit.Opened(this, delegate { Native.Fit(Handle, at[0], at[1], size[0], size[1]); }, delegate
        {
            if (tip[0] >= 0) new Tip(tip[0], tip[1]).Show();
            if (!quiet) Native.Front(Handle);
            log.Note("app", "ready", kit.WindowOf(this).Add("frame", Native.Frame(Handle)));
            LookAtDesk();
            timer.Tick += delegate { LookAtDesk(); };
            timer.Start();
        });
    }

    protected override bool ShowWithoutActivation { get { return quiet; } }

    /// Looks again and again, and writes only what changed. The first look is the start value.
    void LookAtDesk()
    {
        IntPtr front = Native.GetForegroundWindow(), top = Native.Top();
        Point at = Cursor.Position;
        int app = Native.Process(front);
        if (New("app", app)) log.Note("desk", "front_app", app == 0 ? null : new Fields { { "front_app", new Fields { { "name", Named(app) }, { "pid", app } } } });
        if (New("window", top)) log.Note("desk", "front_window", top == IntPtr.Zero ? null : new Fields { { "front_window", new Fields { { "window_id", top.ToInt64() }, { "pid", Native.Process(top) }, { "title", Native.Title(top) }, { "frame", Native.Frame(top) } } } });
        if (New("pointer", at)) log.Note("desk", "pointer", new Fields { { "screen_x", at.X }, { "screen_y", at.Y } });
        if (New("active", front)) log.Note("desk", "active_window", new Fields { { "window_id", front.ToInt64() } });
    }

    bool New(string name, object now)
    {
        string old, text = now.ToString();
        bool changed = !last.TryGetValue(name, out old) || old != text;
        last[name] = text;
        return changed;
    }

    /// The name of a process, or an empty text when it is gone already.
    static string Named(int process)
    {
        try { using (Process one = Process.GetProcessById(process)) return one.ProcessName; }
        catch (ArgumentException) { return ""; }
        catch (InvalidOperationException) { return ""; }
    }

    [STAThread]
    static int Main(string[] words)
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        var set = new Flags("Cover", 800, 640, 180, 130);
        set["quiet"] = false;
        set["tip"] = new double[] { -1, -1 };
        set.Read(words, false);
        // Windows Forms would open a window of its own to tell a fault, and the test would wait for ever.
        Application.ThreadException += delegate(object sender, ThreadExceptionEventArgs e) { Console.Error.WriteLine(e.Exception); Environment.Exit(1); };
        Application.Run(new Cover(set));
        return 0;
    }
}
