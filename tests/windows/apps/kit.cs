// What both apps share about controls: their ids, the watch on their values, and the notes on input and windows.
//
// It follows tests/linux/apps/kit.py, so that the lines of all systems read the same. The points of a window count from the left top
// corner of its visible frame, title bar included, because that is what the driver uses on Windows.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Windows.Forms;

/// One input message, with what it told the app.
public sealed class Cause
{
    public string Event;
    public IntPtr Window, W, L;
    public int Message;
    /// The point, the button and the modifiers. A line about a control has them too while the message is at work.
    public Fields Place = new Fields();
    /// What only the line about the input itself has.
    public Fields More = new Fields();
    public Point Local;
    public double Across, Up;
    public string Letter;
    public int Key;
    public bool Held;

    public bool Is(int message, IntPtr w, IntPtr l) { return Message == message && W == w && L == l; }
}

/// A window that Donor or Cover opens, with what the log has about it.
sealed class Pane
{
    public Form Form;
    public bool Open, Small, Front, Due;
    public int[] Frame;
    public string Focus;
}

/// Sees every message of one window before and after the window does.
sealed class Tap : NativeWindow
{
    readonly Kit kit;
    public readonly Control Owner;

    public Tap(Kit kit, Control owner, IntPtr window) { this.kit = kit; Owner = owner; AssignHandle(window); }

    protected override void WndProc(ref Message m)
    {
        // The window can change the message, or be gone after it.
        Message copy = m;
        Cause before = kit.Arrived(Owner, copy);
        try { base.WndProc(ref m); }
        finally { kit.Done(Owner, copy, before); }
    }

    protected override void OnHandleChange() { if (Handle == IntPtr.Zero) kit.Lost(this); }

    /// Windows Forms would drop a fault in here without a word.
    protected override void OnThreadException(Exception e) { Application.OnThreadException(e); }
}

public sealed class Kit : IMessageFilter
{
    sealed class Watch { public Control Control; public Func<object> Read; public string Last; public bool Tells, Told; public int Since; }
    sealed class Area { public Control Control; public Func<int[]> Read; public int[] Last; }

    public readonly Log Log;
    /// Runs after each line about a control. Donor shows it in its status line.
    public Action<string, string, object> After = delegate { };
    /// A drop-down that shows over the main window and belongs to its places.
    public ToolStripDropDown Popover;

    readonly List<Watch> watches = new List<Watch>();
    readonly List<Area> areas = new List<Area>();
    readonly List<Pane> panes = new List<Pane>();
    readonly Dictionary<IntPtr, Tap> taps = new Dictionary<IntPtr, Tap>();
    readonly Dictionary<IntPtr, int[]> dialogs = new Dictionary<IntPtr, int[]>();
    readonly Dictionary<IntPtr, string> titles = new Dictionary<IntPtr, string>();
    readonly Timer timer = new Timer { Interval = 50 };
    readonly object hook;
    /// The message that a control works on, and the one that came out of the queue and did not get to a control yet.
    Cause current, queued;
    bool active, settling;
    int clicks = 1;

    public Kit(Log log)
    {
        Log = log;
        log.Active = delegate { return Native.Ours(Native.GetForegroundWindow()); };
        Application.AddMessageFilter(this);
        Application.Idle += delegate { queued = null; };
        hook = Native.OnFront(LookAtFront);
        timer.Tick += delegate { Look(); };
        timer.Start();
    }

    // Controls

    /// Gives a control its fixed id, and a spoken name if it has no title of its own.
    public T Name<T>(T control, string id, string label = null) where T : Control
    {
        control.Name = id;
        if (label != null) control.AccessibleName = label;
        return control;
    }

    /// The text as a person sees it. Only the two signs together break a line in a field of Windows. One sign alone does not, so it shows
    /// here as the symbol for itself.
    public static string Seen(TextBox box) { return box.Text.Replace("\r\n", "\u0001").Replace('\r', '\u240D').Replace('\n', '\u240A').Replace('\u0001', '\n'); }

    /// The id of the nearest named control: the control itself or one around it.
    static string Id(Control control)
    {
        for (; control != null; control = Outside(control)) if (!string.IsNullOrEmpty(control.Name)) return control.Name;
        return null;
    }

    static Control Outside(Control control)
    {
        var menu = control as ContextMenuStrip;
        return menu != null ? menu.SourceControl : control.Parent;
    }

    /// The window of a control. What drops down belongs to the main window.
    Form Home(Control control)
    {
        Form form = control == null ? null : control.FindForm();
        return form ?? (panes.Count > 0 ? panes[0].Form : null);
    }

    public void Watched(Control control, Func<object> read, bool tells = true)
    {
        var one = new Watch { Control = control, Read = read, Last = Json.Text(read()), Tells = tells };
        if (control is ListView) ((ListView)control).ItemSelectionChanged += delegate { one.Told = true; };
        else if (control is TreeView) ((TreeView)control).AfterSelect += delegate { one.Told = true; };
        else if (control is ListBox) ((ListBox)control).SelectedIndexChanged += delegate { one.Told = true; };
        else if (control is TabControl) ((TabControl)control).SelectedIndexChanged += delegate { one.Told = true; };
        else if (control is CheckBox) 
        {
            // The first of the two comes when a box goes on or off, and the second one also when it gets mixed.
            ((CheckBox)control).CheckedChanged += delegate { one.Told = true; };
            ((CheckBox)control).CheckStateChanged += delegate { one.Told = true; };
        }
        else if (control is ComboBox)
        {
            ((ComboBox)control).SelectedIndexChanged += delegate { one.Told = true; };
            control.TextChanged += delegate { one.Told = true; };
        }
        else if (control is TextBox) control.TextChanged += delegate { one.Told = true; };
        else one.Tells = false;
        watches.Add(one);
    }

    public void Forget(Control root)
    {
        watches.RemoveAll(delegate(Watch one) { return one.Control == root || root.Contains(one.Control); });
        areas.RemoveAll(delegate(Area one) { return one.Control == root || root.Contains(one.Control); });
    }

    public object Value(Control control)
    {
        Watch one = watches.FindLast(delegate(Watch w) { return w.Control == control; });
        return one == null ? null : one.Read();
    }

    /// Writes "change" for each value that differs from the last one that the log has, and what else no message tells.
    /// A value that a program put into a control without a word to the app is "unheard" instead.
    public void Look()
    {
        foreach (Watch one in watches.ToArray())
        {
            object now = one.Read();
            string text = Json.Text(now);
            bool told = one.Told || !one.Tells;
            one.Told = false;
            if (text == one.Last) { one.Since = 0; continue; }
            // The word to the app can follow the new value as mail.
            if (!told && !settling)
            {
                if (one.Since == 0) one.Since = Math.Max(Environment.TickCount, 1);
                if (Environment.TickCount - one.Since < 500) continue;
            }
            one.Since = 0;
            one.Last = text;
            if (!settling) Say(told ? "change" : "unheard", one.Control.Name, one.Control, now);
        }
        LookAtAreas();
        LookAtFront();
        foreach (Pane pane in panes.ToArray()) LookAtFrame(pane);
        LookAtDialogs();
    }

    /// A control can choose a first row while a page opens. That is the start value and no change.
    public void Settle()
    {
        settling = true;
        Later(0.1, delegate { Look(); settling = false; });
    }

    /// One line about a control. The pointer members are there only while an input message is at work, so a press without them came
    /// through UI Automation.
    public void Say(string name, string id, Control at, object value, Fields more = null)
    {
        Cause cause = current ?? queued;
        var line = new Fields { { "control", id } }.Add(WindowOf(Home(at))).Add("value", value);
        Log.Note("control", name, line.Add(cause == null ? null : cause.Place).Add(more));
        After(name, id, value);
    }

    /// Notes what a control told the app, after the value was looked at.
    public void Told(Control control, string name = "action")
    {
        Look();
        Say(name, control.Name, control, Value(control));
    }

    public T Press<T>(T button, string title, string id, Action body = null, string label = null) where T : ButtonBase
    {
        button.Text = title;
        button.UseMnemonic = false;
        Name(button, id, label);
        button.Click += delegate { Told(button, "press"); if (body != null) body(); };
        return button;
    }

    public Button Press(string title, string id, Action body = null, string label = null) { return Press(new Button(), title, id, body, label); }

    /// Runs `work` once after this time.
    public static void Later(double seconds, Action work)
    {
        var one = new Timer { Interval = Math.Max(1, (int)(seconds * 1000)) };
        one.Tick += delegate { one.Dispose(); work(); };
        one.Start();
    }

    /// Runs `work`, which reads messages itself, so nothing in it belongs to the message that started it.
    public void Loose(Action work)
    {
        Cause before = current;
        current = queued = null;
        try { work(); } finally { current = before; }
    }

    // Scroll areas

    /// Writes "scroll" with the new position, whoever moved it.
    public void Scrolls(Control area, Func<int[]> read) { areas.Add(new Area { Control = area, Read = read, Last = new[] { 0, 0 } }); }

    void LookAtAreas()
    {
        foreach (Area one in areas.ToArray())
        {
            if (!one.Control.Visible || !one.Control.IsHandleCreated) continue;
            int[] now = one.Read();
            if (now.SequenceEqual(one.Last)) continue;
            one.Last = now;
            Say("scroll", one.Control.Name, one.Control, now);
            Places(Home(one.Control));
        }
    }

    // Windows

    public Fields WindowOf(Form form)
    {
        return form == null || !form.IsHandleCreated ? null : new Fields { { "window", form.Text }, { "window_id", form.Handle.ToInt64() } };
    }

    void Note(string name, Pane pane) { Log.Note("window", name, WindowOf(pane.Form).Add("frame", pane.Frame)); }

    /// Call once for each window, before it shows. `fit` puts it into its place, and `then` runs when the log has the line "open".
    public void Opened(Form form, Action fit, Action then = null)
    {
        var pane = new Pane { Form = form };
        panes.Add(pane);
        Follow(form);
        form.Shown += delegate
        {
            fit();
            pane.Frame = Native.Frame(form.Handle);
            pane.Small = Native.IsIconic(form.Handle);
            pane.Open = true;
            Note("open", pane);
            if (then != null) then();
            Places(form);
        };
        form.FormClosed += delegate
        {
            panes.Remove(pane);
            Log.Note("window", "close", new Fields { { "window", form.Text } });
            Forget(form);
        };
    }

    void LookAtFrame(Pane pane)
    {
        if (!pane.Open || !pane.Form.IsHandleCreated) return;
        bool small = Native.IsIconic(pane.Form.Handle);
        if (small != pane.Small)
        {
            pane.Small = small;
            Note(small ? "minimize" : "restore", pane);
        }
        if (small) return;
        int[] now = Native.Frame(pane.Form.Handle), old = pane.Frame;
        if (now.SequenceEqual(old)) return;
        pane.Frame = now;
        if (now[2] != old[2] || now[3] != old[3])
        {
            Note("resize", pane);
            Places(pane.Form);
        }
        if (now[0] != old[0] || now[1] != old[1]) Note("move", pane);
    }

    /// Windows makes a window the active one of its app also while the app stays behind, so only the front window counts here.
    void LookAtFront()
    {
        IntPtr front = Native.GetForegroundWindow();
        foreach (Pane pane in panes.ToArray()) if (pane.Form.IsHandleCreated && pane.Front && pane.Form.Handle != front) Key(pane, false);
        foreach (Pane pane in panes.ToArray()) if (pane.Form.IsHandleCreated && !pane.Front && pane.Form.Handle == front) Key(pane, true);
        AppActive(Native.Ours(front));
    }

    void Key(Pane pane, bool on)
    {
        pane.Front = on;
        if (pane.Frame == null) pane.Frame = Native.Frame(pane.Form.Handle);
        Note(on ? "key" : "resign_key", pane);
    }

    void AppActive(bool on)
    {
        if (on == active) return;
        active = on;
        Log.Note("app", on ? "active" : "inactive", null);
    }

    /// The dialogs of Windows itself are no forms, so this looks for them.
    void LookAtDialogs()
    {
        List<IntPtr> open = Native.Dialogs();
        foreach (IntPtr window in open)
        {
            int[] now = Native.Frame(window), old;
            bool known = dialogs.TryGetValue(window, out old);
            if (known && now.SequenceEqual(old)) continue;
            dialogs[window] = now;
            titles[window] = Native.Title(window);
            var line = new Func<Fields>(delegate { return new Fields { { "window", titles[window] }, { "window_id", window.ToInt64() }, { "frame", now } }; });
            if (!known) { Log.Note("window", "open", line()); continue; }
            if (now[2] != old[2] || now[3] != old[3]) Log.Note("window", "resize", line());
            if (now[0] != old[0] || now[1] != old[1]) Log.Note("window", "move", line());
        }
        foreach (IntPtr window in dialogs.Keys.Except(open).ToArray())
        {
            Log.Note("window", "close", new Fields { { "window", titles[window] } });
            dialogs.Remove(window);
            titles.Remove(window);
        }
    }

    /// Writes a moment later where each control is, so one scroll or one resize gives one line.
    public void Places(Form form)
    {
        Pane pane = panes.Find(delegate(Pane one) { return one.Form == form; });
        if (pane == null || pane.Due) return;
        pane.Due = true;
        Later(0.15, delegate
        {
            pane.Due = false;
            Look();
            if (panes.Contains(pane) && pane.Open && !pane.Small) Log.Note("app", "places", WindowOf(form).Add("controls", Visible(form)));
        });
    }

    /// The part of each named control that a person can see: [left, top, width, height] in the window.
    Fields Visible(Form form)
    {
        int[] frame = Native.Frame(form.Handle);
        var found = new Fields();
        Visit(form, new Rectangle(frame[0], frame[1], frame[2], frame[3]), frame, found);
        if (Popover != null && Popover.Visible && form == panes[0].Form) Visit(Popover, Popover.Bounds, frame, found);
        return found;
    }

    static void Visit(Control control, Rectangle shown, int[] frame, Fields found)
    {
        shown = Rectangle.Intersect(shown, control.RectangleToScreen(control.ClientRectangle));
        foreach (Control one in control.Controls)
        {
            if (!one.Visible || !one.IsHandleCreated) continue;
            Native.Edges r;
            Native.GetWindowRect(one.Handle, out r);
            Rectangle seen = Rectangle.Intersect(shown, Rectangle.FromLTRB(r.Left, r.Top, r.Right, r.Bottom));
            if (seen.Width <= 0 || seen.Height <= 0) continue;
            if (!string.IsNullOrEmpty(one.Name)) found.Add(one.Name, new[] { seen.Left - frame[0], seen.Top - frame[1], seen.Width, seen.Height });
            Visit(one, seen, frame, found);
        }
    }

    // Input

    /// Puts a tap on each window of a control and of all that is or comes inside it.
    public void Follow(Control control)
    {
        if (control.IsHandleCreated) Attach(control);
        control.HandleCreated += delegate { Attach(control); };
        control.ControlAdded += delegate(object sender, ControlEventArgs e) { Follow(e.Control); };
        foreach (Control one in control.Controls) Follow(one);
    }

    void Attach(Control control)
    {
        Attach(control, control.Handle);
        // These have windows inside that are no controls of Windows Forms: the field and the list of a combo box, the head of a table.
        if (!(control is ComboBox || control is ListView)) return;
        AttachInside(control);
    }

    public void AttachInside(Control control)
    {
        control.BeginInvoke(new Action(delegate
        {
            foreach (IntPtr one in Native.Inside(control.Handle)) Attach(control, one);
            if (control is ComboBox) Attach(control, Native.ListOf(control.Handle));
        }));
    }

    void Attach(Control owner, IntPtr window) { if (window != IntPtr.Zero && !taps.ContainsKey(window)) taps[window] = new Tap(this, owner, window); }

    internal void Lost(Tap tap)
    {
        foreach (IntPtr one in taps.Where(delegate(KeyValuePair<IntPtr, Tap> pair) { return pair.Value == tap; }).Select(delegate(KeyValuePair<IntPtr, Tap> pair) { return pair.Key; }).ToArray()) taps.Remove(one);
    }

    /// A message from the queue passes here before a menu or a default button can take it away from the control.
    public bool PreFilterMessage(ref Message m)
    {
        queued = null;
        Tap tap;
        if (!Input(m.Msg) || !taps.TryGetValue(m.HWnd, out tap)) return false;
        queued = Read(tap.Owner, m);
        Write(tap.Owner, queued);
        return false;
    }

    /// A message that another program sends, and does not post, comes only here.
    internal Cause Arrived(Control owner, Message m)
    {
        Cause before = current;
        if (!Input(m.Msg)) return before;
        if (queued != null && queued.Window == m.HWnd && queued.Is(m.Msg, m.WParam, m.LParam)) current = queued;
        // A control hands a message that it does not use to the one around it.
        else if (current == null || !current.Is(m.Msg, m.WParam, m.LParam))
        {
            current = Read(owner, m);
            Write(owner, current);
        }
        queued = null;
        return before;
    }

    internal void Done(Control owner, Message m, Cause before)
    {
        // 0x114 and 0x115 are the messages of the scroll bars.
        if (areas.Count > 0 && (m.Msg == 0x114 || m.Msg == 0x115 || Input(m.Msg))) LookAtAreas();
        current = before;
        // WM_SIZE, WM_ACTIVATE, WM_SETFOCUS and WM_WINDOWPOSCHANGED.
        if (m.Msg == 6) Activated(owner as Form, m);
        else if (m.Msg == 7) Focused(owner);
        else if ((m.Msg == 5 || m.Msg == 0x47) && owner is Form) foreach (Pane pane in panes.ToArray()) if (pane.Form == owner) LookAtFrame(pane);
    }

    /// A front that goes away and comes back at once leaves only these messages, so a loss is written without a look at the front.
    void Activated(Form form, Message m)
    {
        if ((m.WParam.ToInt64() & 0xFFFF) != 0) { LookAtFront(); return; }
        Pane pane = panes.Find(delegate(Pane one) { return one.Form == form; });
        if (pane == null || !pane.Front) return;
        Key(pane, false);
        if (!Native.Ours(m.LParam)) AppActive(false);
    }

    void Focused(Control owner)
    {
        Form form = Home(owner);
        Pane pane = panes.Find(delegate(Pane one) { return one.Form == form; });
        string id = Id(owner) ?? "none";
        if (pane == null || pane.Focus == id) return;
        pane.Focus = id;
        Log.Note("control", "focus", new Fields { { "control", id } }.Add(WindowOf(form)));
    }

    static bool Input(int message) { return message >= 0x200 && message <= 0x20E || message >= 0x100 && message <= 0x109 && message != 0x103 && message != 0x107 && message != 0x108 || message == 0x7B; }

    void Write(Control owner, Cause cause)
    {
        string device, origin;
        Native.Source(out device, out origin);
        Log.Note("input", cause.Event, new Fields { { "control", Id(owner) } }.Add(WindowOf(Home(owner))).Add(cause.Place).Add(cause.More).Add("device", device).Add("origin", origin));
    }

    /// What a message says. The place, the button and the buttons that are down come from the message itself, and the modifiers from the
    /// keyboard: no message of a key has them.
    Cause Read(Control owner, Message m)
    {
        long w = m.WParam.ToInt64(), l = m.LParam.ToInt64();
        var cause = new Cause { Window = m.HWnd, Message = m.Msg, W = m.WParam, L = m.LParam };
        List<string> modifiers = Native.Modifiers();
        if (m.Msg <= 0x109 && m.Msg != 0x7B)
        {
            if (m.Msg == 0x102 || m.Msg == 0x106 || m.Msg == 0x109)
            {
                cause.Event = "character";
                cause.Letter = m.Msg == 0x109 && w > 0xFFFF && w <= 0x10FFFF ? char.ConvertFromUtf32((int)w) : ((char)w).ToString();
                cause.More.Add("key", cause.Letter);
            }
            else
            {
                bool down = m.Msg == 0x100 || m.Msg == 0x104;
                cause.Key = (int)w;
                cause.Letter = Native.Letter(cause.Key, (int)(l >> 16) & 0xFF);
                // Shift, Control, Alt and the Windows keys.
                bool modifier = w >= 16 && w <= 18 || w >= 160 && w <= 165 || w == 91 || w == 92;
                cause.Event = modifier ? "modifiers" : down ? "key_down" : "key_up";
                cause.More.Add("key", cause.Letter ?? ((Keys)w).ToString()).Add("key_code", cause.Key);
                if (down) cause.More.Add("repeat", (l >> 30 & 1) != 0);
            }
            cause.Place.Add("modifiers", modifiers);
            return cause;
        }
        var at = new Point((short)(l & 0xFFFF), (short)(l >> 16 & 0xFFFF));
        bool wheel = m.Msg == 0x20A || m.Msg == 0x20E, menu = m.Msg == 0x7B;
        cause.Local = wheel || menu ? owner.PointToClient(at) : at;
        if (!wheel && !menu) Native.ClientToScreen(m.HWnd, ref at);
        // The context menu key has no point.
        if (!menu || l != -1 && l != 0xFFFFFFFF)
        {
            Form form = Home(owner);
            int[] frame = form == null ? new[] { 0, 0 } : Native.Frame(form.Handle);
            cause.Place.Add("x", at.X - frame[0]).Add("y", at.Y - frame[1]).Add("screen_x", at.X).Add("screen_y", at.Y);
        }
        var held = new List<int>();
        if ((w & 1) != 0) held.Add(0);
        if ((w & 2) != 0) held.Add(1);
        if ((w & 16) != 0) held.Add(2);
        if (menu) cause.Event = "context_menu";
        else if (wheel)
        {
            cause.Event = "scroll";
            double turned = (short)(w >> 16 & 0xFFFF) / 120.0;
            // A positive value shows what is above or at the left.
            cause.Across = m.Msg == 0x20E ? -turned : 0;
            cause.Up = m.Msg == 0x20A ? turned : 0;
            cause.More.Add("dx", cause.Across).Add("dy", cause.Up);
        }
        else if (m.Msg == 0x200)
        {
            cause.Held = held.Count > 0;
            cause.Event = cause.Held ? "mouse_drag" : "mouse_move";
            if (cause.Held) cause.Place.Add("button", held[0]);
            cause.More.Add("buttons", held);
        }
        else
        {
            // Down, up and double click follow each other for each of the four kinds of buttons.
            // The message of the wheel lies between the third kind and the fourth.
            int number = m.Msg - (m.Msg > 0x20A ? 0x202 : 0x201), kind = number / 3, step = number % 3;
            cause.Event = step == 1 ? "mouse_up" : "mouse_down";
            // Only the message for a double click tells an app of one.
            if (step != 1) clicks = step == 2 ? 2 : 1;
            int button = kind < 3 ? kind : 2 + (int)(w >> 16 & 0xFFFF);
            cause.Place.Add("button", button).Add("clicks", clicks);
            cause.More.Add("buttons", held);
        }
        cause.Place.Add("modifiers", modifiers);
        return cause;
    }

    /// The input at work, for a control that writes down what it gets.
    public Cause Current { get { return current; } }
    public bool InFront(Form form) { return form != null && form.Handle == Native.GetForegroundWindow(); }
}
