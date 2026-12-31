// The page canvas: two areas that write down the raw input that they receive.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Windows.Forms;

/// Words that let the mouse through to what lies below them.
sealed class Through : Label
{
    protected override void WndProc(ref Message m)
    {
        // WM_NCHITTEST: -1 says "not me, the window below".
        if (m.Msg == 0x84) { m.Result = new IntPtr(-1); return; }
        base.WndProc(ref m);
    }
}

/// Draws a dot for each press and a line for each drag, so a picture shows them too. The strict one ignores the click that wakes its
/// window, as many apps of Windows do.
sealed class Canvas : Control
{
    readonly Kit kit;
    readonly bool free;
    readonly List<Point> dots = new List<Point>(), line = new List<Point>();
    readonly double[] total = { 0, 0 };
    Point last;

    public Canvas(Kit kit, bool free)
    {
        this.kit = kit;
        this.free = free;
        DoubleBuffered = true;
        BackColor = Color.White;
        AccessibleRole = AccessibleRole.Grouping;
        SetStyle(ControlStyles.Selectable, true);
    }

    /// The canvas uses each key itself. Tab and the arrows would move the focus otherwise.
    protected override bool IsInputKey(Keys key) { return true; }
    protected override bool IsInputChar(char letter) { return true; }

    protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); kit.Say("enter", Name, this, null); }
    protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); kit.Say("leave", Name, this, null); }

    protected override void WndProc(ref Message m)
    {
        // WM_MOUSEACTIVATE: 2 wakes the window and takes the click away.
        if (m.Msg == 0x21 && !free && !kit.InFront(FindForm())) { m.Result = new IntPtr(2); return; }
        Cause cause = kit.Current;
        if (cause == null || cause.Window != m.HWnd || !cause.Is(m.Msg, m.WParam, m.LParam)) { base.WndProc(ref m); return; }
        switch (cause.Event)
        {
            case "mouse_down":
                // A click that a program posts wakes no window, and the message above does not come.
                if (!free && !kit.InFront(FindForm())) return;
                Focus();
                base.WndProc(ref m);
                Note("down", cause);
                dots.Add(cause.Local);
                line.Clear();
                line.Add(cause.Local);
                break;
            case "mouse_up":
                base.WndProc(ref m);
                Note("up", cause);
                break;
            case "mouse_move":
            case "mouse_drag":
                base.WndProc(ref m);
                // Windows sends a move also when a window below the pointer changes. Such a one has no new place.
                if (cause.Local == last) return;
                Note(cause.Held ? "drag" : "move", cause);
                if (cause.Held) line.Add(cause.Local);
                break;
            case "scroll":
                total[0] += cause.Across;
                total[1] += cause.Up;
                Note("scroll", cause, new Fields { { "dx", cause.Across }, { "dy", cause.Up }, { "total", total } });
                break;
            case "key_down":
            case "key_up":
                kit.Say(cause.Event, Name, this, cause.Letter, new Fields { { "key_code", cause.Key } });
                return;
            case "modifiers":
                kit.Say("modifiers", Name, this, null, new Fields { { "key_code", cause.Key } });
                return;
            case "character":
                // The keys above and the line about the input tell it.
                return;
            default:
                base.WndProc(ref m);
                return;
        }
        last = cause.Local;
        Invalidate();
    }

    void Note(string name, Cause cause, Fields more = null)
    {
        kit.Say(name, Name, this, null, new Fields { { "local_x", cause.Local.X }, { "local_y", cause.Local.Y } }.Add(more));
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        using (var red = new SolidBrush(Color.FromArgb(free ? 64 : 26, 255, 51, 51))) e.Graphics.FillRectangle(red, ClientRectangle);
        foreach (Point dot in dots) e.Graphics.FillEllipse(Brushes.Black, dot.X - 3, dot.Y - 3, 6, 6);
        if (line.Count > 1) using (var pen = new Pen(Color.Red, 2)) e.Graphics.DrawLines(pen, line.ToArray());
    }
}

sealed partial class Donor
{
    void CanvasPage(Panel p)
    {
        Put(p, kit.Name(new Canvas(kit, true), "canvas", "Canvas"), 20, 16, 480, 240);
        // A row of a list is often only words for accessibility, and the list below takes the click.
        Put(p, new Through { Text = "Blood type", UseMnemonic = false, BackColor = Color.White }, 380, 220, 100, 18).BringToFront();
        Put(p, kit.Name(new Canvas(kit, false), "strict-canvas", "Strict canvas"), 20, 272, 480, 120);
    }
}
