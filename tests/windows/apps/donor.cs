// Donor for Windows with Windows Forms: the pages, the controls and the log lines of tests/linux/apps/donor.py. README.md says what
// differs. This file holds the start and the main window.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.Versioning;
using System.Threading;
using System.Windows.Forms;

[assembly: AssemblyTitle("Donor")]
[assembly: AssemblyProduct("Donor")]
[assembly: AssemblyVersion("1.0.0.0")]
// Without this, Windows Forms gives its controls the UI Automation of 2010.
[assembly: TargetFramework(".NETFramework,Version=v4.8")]

/// A window that opens without the front and the keyboard, unless somebody asks for them.
class Window : Form
{
    public bool Quiet = true;
    /// How high the title bar is that the window draws itself, or 0.
    public int Bar;

    public Window(string title)
    {
        Text = title;
        AutoScaleMode = AutoScaleMode.None;
        Font = new Font("Segoe UI", 12, GraphicsUnit.Pixel);
        StartPosition = FormStartPosition.Manual;
    }

    protected override bool ShowWithoutActivation { get { return Quiet; } }

    protected override void WndProc(ref Message m)
    {
        base.WndProc(ref m);
        // WM_NCHITTEST: a window with a bar of its own says itself where a person can move it and pull it larger.
        if (m.Msg != 0x84 || Bar == 0 || m.Result != new IntPtr(1)) return;
        Point at = PointToClient(new Point((short)(m.LParam.ToInt64() & 0xFFFF), (short)(m.LParam.ToInt64() >> 16 & 0xFFFF)));
        const int edge = 5;
        int across = at.X < edge ? 1 : at.X >= Width - edge ? 2 : 0, down = at.Y < edge ? 3 : at.Y >= Height - edge ? 6 : 0;
        // The numbers of Windows count left, right, top, its two corners, bottom, its two corners from 10 on.
        if (across + down > 0) m.Result = new IntPtr(9 + across + down);
        else if (at.Y < Bar) m.Result = new IntPtr(2);
    }
}

/// Draws the title bar of `--own-bar`. The mouse goes through it to the window.
sealed class OwnBar : Control
{
    public OwnBar() { Dock = DockStyle.Top; BackColor = Color.FromArgb(222, 214, 208); SetStyle(ControlStyles.Selectable, false); }

    protected override void WndProc(ref Message m)
    {
        if (m.Msg == 0x84) m.Result = new IntPtr(-1); else base.WndProc(ref m);
    }

    protected override void OnPaint(PaintEventArgs e) { TextRenderer.DrawText(e.Graphics, Text, Font, ClientRectangle, Color.Black); }
}

/// Takes each move of a drag, each key or each turn of the wheel slowly, as an app does that has more work than time. The messages of a
/// driver that sends them faster wait in the queue, and a question to a window goes ahead of them. Each number is the time for one
/// message in milliseconds, and 0 is no time.
sealed class Slow : IMessageFilter
{
    readonly int drag, keys, wheel;

    public Slow(int drag, int keys, int wheel) { this.drag = drag; this.keys = keys; this.wheel = wheel; }

    public bool PreFilterMessage(ref Message m)
    {
        int time = 0;
        // WM_MOUSEMOVE with the left button held.
        if (m.Msg == 0x200 && (m.WParam.ToInt64() & 1) != 0) time = drag;
        // WM_KEYDOWN and WM_CHAR.
        if (m.Msg == 0x100 || m.Msg == 0x102) time = keys;
        // WM_MOUSEWHEEL, WM_MOUSEHWHEEL, and the words WM_HSCROLL and WM_VSCROLL of a scroll bar.
        if (m.Msg == 0x20A || m.Msg == 0x20E || m.Msg == 0x114 || m.Msg == 0x115) time = wheel;
        if (time > 0) Thread.Sleep(time);
        return false;
    }
}

/// Lets the keys that a program sends as signs pile up, as a busy app does that reads ahead. Windows keeps only the sign of the last one
/// that the app has read, so a program that sends the next sign too early gets it several times.
sealed class Gulp : IMessageFilter
{
    public bool PreFilterMessage(ref Message m)
    {
        // 0xE7 is VK_PACKET.
        if (m.Msg != 0x100 || (m.WParam.ToInt64() & 0xFF) != 0xE7) return false;
        Thread.Sleep(5);
        Native.Gulp(m);
        return true;
    }
}

sealed partial class Donor : Window
{
    static readonly string[] Pages = { "buttons", "text", "choices", "table", "outline", "scroll", "tabs", "canvas", "drag", "dialogs", "big", "labels", "changes", "letter", "strict" };

    /// The methods of the pages, in the order of their names.
    Action<Panel>[] Makers() { return new Action<Panel>[] { ButtonsPage, TextPage, ChoicesPage, TablePage, OutlinePage, ScrollPage, TabsPage, CanvasPage, DragPage, DialogsPage, BigPage, LabelsPage, ChangesPage, LetterPage, StrictPage }; }

    readonly Flags set;
    readonly Log log;
    // True from the moment in which the app ends itself.
    static bool ending;
    readonly Kit kit;
    readonly Label status = new Label { Text = "Ready", Dock = DockStyle.Bottom, Height = 26, Padding = new Padding(12, 0, 0, 0), TextAlign = ContentAlignment.MiddleLeft, UseMnemonic = false };
    Panel page;
    string shown;

    Donor(Flags set) : base(set.Word("title"))
    {
        this.set = set;
        log = new Log(set.Word("log"), Text);
        kit = new Kit(log);
        kit.After = Tell;
        Quiet = !set.Has("activate");
        int[] at = set.Pair("at"), size = set.Pair("size");
        // The frame gets its exact place when the window shows. Then Windows knows how wide the edges are that nobody sees.
        Bounds = new Rectangle(at[0], at[1], size[0], size[1]);
        kit.Name(status, "status");
        Controls.Add(status);
        Controls.Add(MainMenuStrip = MenuBar());
        if (set.Has("no-bar") || set.Has("own-bar") || set.Word("state") == "fullscreen") FormBorderStyle = FormBorderStyle.None;
        if (set.Has("own-bar"))
        {
            Bar = 34;
            Padding = new Padding(5);
            Controls.Add(new OwnBar { Text = Text, Height = Bar - 5 });
        }
        OpenPage(set.Word("page"));
        kit.Opened(this, Place, Ready);
    }

    /// The page and what happened last. A picture of the window shows it too.
    void Tell(string name, string id, object value)
    {
        string text = value == null ? "" : value is string ? " " + value : " " + Json.Text(value);
        status.Text = name + " " + id + text.Substring(0, Math.Min(text.Length, 81)).Replace("\r", "").Replace("\n", " ");
    }

    void Place()
    {
        int[] at = set.Pair("at"), size = set.Pair("size");
        string state = set.Word("state");
        if (state == "fullscreen")
        {
            Rectangle all = Screen.FromPoint(new Point(at[0], at[1])).Bounds;
            Native.Fit(Handle, all.X, all.Y, all.Width, all.Height);
            return;
        }
        if (state == "normal")
        {
            Size around = Native.Around(Handle);
            MinimumSize = new Size(480, 360) + around;
            MaximumSize = new Size(1100, 760) + around;
        }
        Native.Fit(Handle, at[0], at[1], size[0], size[1]);
        if (state != "maximized") return;
        // 3 is SW_SHOWMAXIMIZED, which also asks for the front.
        if (Quiet) Native.Still(delegate { Native.ShowWindow(Handle, 3); }); else Native.ShowWindow(Handle, 3);
    }

    void Ready()
    {
        // A list can choose its first row when the window comes to the front.
        kit.Settle();
        if (!Quiet) Native.Front(Handle);
        if (set.Word("state") == "fullscreen") log.Note("window", "fullscreen", kit.WindowOf(this).Add("frame", Native.Frame(Handle)));
        if (set.Has("second")) OpenSecond();
        if (set.Word("tell") != "")
        {
            var found = new Fields();
            foreach (string name in set.Word("tell").Split(',')) found.Add(name, Environment.GetEnvironmentVariable(name));
            log.Note("app", "environment", found);
        }
        if (set.Word("push") != "none") Kit.Later(set.Number("delay"), Push);
        log.Note("app", "ready", new Fields { { "page", shown } }.Add(kit.WindowOf(this)).Add("frame", Native.Frame(Handle)));
        if (set.Open.Count > 0) log.Note("app", "open", new Fields { { "urls", set.Open } });
    }

    /// Shows the window before the app takes its first message, as an app does that still loads.
    void Doze(int time)
    {
        Show();
        log.Note("app", "ready", new Fields { { "page", shown } }.Add(kit.WindowOf(this)).Add("frame", Native.Frame(Handle)));
        Thread.Sleep(time);
    }

    void Push()
    {
        log.Note("app", "page", new Fields { { "pushes", set.Word("push") } });
        if (set.Word("push") == "window") Native.Raise(Handle); else Activate();
    }

    void OpenPage(string name)
    {
        if (page != null)
        {
            ActiveControl = null;
            kit.Forget(page);
            page.Dispose();
        }
        AcceptButton = null;
        page = new Panel();
        shown = name;
        Makers()[Array.IndexOf(Pages, name)](page);
        page.Dock = DockStyle.Fill;
        Controls.Add(page);
        // The page takes the room that the bars leave.
        Controls.SetChildIndex(page, 0);
        kit.Settle();
        status.Text = "Ready";
        log.Note("app", "page", new Fields { { "page", name } });
        kit.Places(this);
    }

    static string Large(string name) { return char.ToUpperInvariant(name[0]) + name.Substring(1); }

    /// Puts a control at a fixed place.
    static T Put<T>(Control p, T control, int x, int y, int width, int height) where T : Control
    {
        control.Bounds = new Rectangle(x, y, width, height);
        p.Controls.Add(control);
        return control;
    }

    static Label Words(Control p, string words, int x, int y, int width = 200)
    {
        return Put(p, new Label { Text = words, UseMnemonic = false, TextAlign = ContentAlignment.MiddleLeft }, x, y, width, 18);
    }

    /// Runs `work` after the message of now. A dialog opens inside of its press, as in most apps, so the press has no end before the answer.
    void Next(Action work) { BeginInvoke(work); }

    [STAThread]
    static int Main(string[] words)
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        // The panels show a folder of the test. A folder for all programs has files that come and go.
        string files = Path.Combine(Path.GetTempPath(), "donor-files");
        var set = new Flags("Donor", 760, 600, 200, 150);
        set["page"] = "buttons";
        set["hang"] = 5.0;
        set["delay"] = 2.0;
        set["slow-start"] = 0.0;
        set["count"] = 5000.0;
        set["files"] = files;
        foreach (string name in new[] { "crash", "tell", "layout" }) set[name] = "";
        set["push"] = "none";
        set["state"] = "normal";
        foreach (string name in new[] { "activate", "second", "own-bar", "no-bar", "gulp" }) set[name] = false;
        foreach (string name in new[] { "slow-drag", "slow-keys", "slow-wheel" }) set[name] = 0.0;
        set.Read(words, true);
        if (!Pages.Contains(set.Word("page"))) Flags.Stop("--page must be one of " + string.Join(", ", Pages));
        if (!new[] { "none", "window", "app" }.Contains(set.Word("push"))) Flags.Stop("--push must be none, window or app");
        if (!new[] { "normal", "maximized", "fullscreen" }.Contains(set.Word("state"))) Flags.Stop("--state must be normal, maximized or fullscreen");
        if (set.Word("layout") != "" && !Native.Layout(set.Word("layout"))) Flags.Stop("--layout must be the name of a keyboard layout, such as 00000407");
        Directory.CreateDirectory(set.Word("files"));
        // Windows Forms would open a window of its own to tell a fault, and the test would wait for ever. The log gets the fault, because
        // nobody reads what the app writes as an error. A control that paints while the app ends finds its graphics gone, and that is none.
        Donor donor = null;
        Application.ThreadException += delegate(object sender, ThreadExceptionEventArgs e)
        {
            if (ending) return;
            Console.Error.WriteLine(e.Exception);
            if (donor != null) donor.log.Note("app", "fault", new Fields { { "text", e.Exception.ToString() } });
            Environment.Exit(1);
        };
        donor = new Donor(set);
        if (set.Has("gulp")) Application.AddMessageFilter(new Gulp());
        Application.AddMessageFilter(new Slow((int)set.Number("slow-drag"), (int)set.Number("slow-keys"), (int)set.Number("slow-wheel")));
        if (set.Number("slow-start") > 0) donor.Doze((int)(set.Number("slow-start") * 1000));
        Application.Run(donor);
        return 0;
    }
}
