// The page dialogs, and the panel of the page letter: a sheet, an alert, the panels for files, a drop-down and more windows.
using System;
using System.Drawing;
using System.IO;
using System.Windows.Forms;

/// A window that stops the one below it. Return and Escape can end it.
sealed class Dialog : Window
{
    public Action Yes = delegate { }, No = delegate { };

    public Dialog(string title, int width, int height) : base(title)
    {
        // It opens as in any app. Windows decides whether it gets the front.
        Quiet = false;
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MinimizeBox = MaximizeBox = ShowInTaskbar = false;
        ClientSize = new Size(width, height);
    }

    protected override bool ProcessDialogKey(Keys key)
    {
        if (key == Keys.Escape) { No(); return true; }
        if (key == Keys.Return && ActiveControl is TextBox) { Yes(); return true; }
        return base.ProcessDialogKey(key);
    }
}

/// A window over all normal windows that never takes the keyboard.
sealed class Palette : Window
{
    public Palette(string title, int width, int height) : base(title)
    {
        FormBorderStyle = FormBorderStyle.FixedToolWindow;
        ShowInTaskbar = false;
        ClientSize = new Size(width, height);
    }

    protected override CreateParams CreateParams
    {
        // WS_EX_NOACTIVATE and WS_EX_TOPMOST.
        get { CreateParams all = base.CreateParams; all.ExStyle |= 0x08000008; return all; }
    }

    protected override void WndProc(ref Message m)
    {
        // WM_MOUSEACTIVATE: 3 leaves the front alone and keeps the click.
        if (m.Msg == 0x21) m.Result = new IntPtr(3); else base.WndProc(ref m);
    }
}

/// A button that takes no focus.
sealed class Light : Button
{
    public Light() { SetStyle(ControlStyles.Selectable, false); }
}

sealed partial class Donor
{
    Window second, inks;

    void DialogsPage(Panel p)
    {
        Put(p, kit.Press("Open sheet", "open-sheet", delegate { OpenSheet(); }), 20, 16, 150, 32);
        Put(p, kit.Press("Show alert", "show-alert", delegate { Alert(null, "show-alert"); }), 20, 56, 150, 32);
        Put(p, kit.Press("Attached alert", "attached-alert", delegate { Alert(this, "attached-alert"); }), 20, 96, 150, 32);
        Put(p, kit.Press("Choose file", "choose-file", delegate { OpenPanel(); }), 190, 16, 150, 32);
        Put(p, kit.Press("Save file", "save-file", delegate { SavePanel(); }), 190, 56, 150, 32);
        Put(p, kit.Press("Second window", "second-window", OpenSecond), 360, 16, 150, 32);
        Button show = null;
        show = Put(p, kit.Press("Show popover", "show-popover", delegate { OpenPopover(show); }), 360, 56, 150, 32);
    }

    void Answer(string id, string value, Fields more = null) { kit.Say("answer", id, this, value, more); }

    /// Shows a dialog in the middle of the main window until somebody ends it.
    void Ask(Dialog d, Form owner)
    {
        int[] frame = Native.Frame(Handle);
        kit.Opened(d, delegate
        {
            int[] own = Native.Frame(d.Handle);
            Native.Fit(d.Handle, frame[0] + (frame[2] - own[2]) / 2, frame[1] + (frame[3] - own[3]) / 2, 0, 0);
        });
        kit.Loose(delegate { d.ShowDialog(owner); });
        d.Dispose();
    }

    void OpenSheet()
    {
        var d = new Dialog("Sheet", 320, 130);
        Words(d, "Name on the bag", 20, 16);
        TextBox name = Field(d, new TextBox(), "sheet-name", "Name on the bag", 20, 40, 280, false);
        string word = "Cancel";
        d.No = d.Close;
        d.Yes = delegate { word = "OK"; d.Close(); };
        Put(d, kit.Press("Cancel", "sheet-cancel", d.No), 110, 84, 90, 32);
        Put(d, kit.Press("OK", "sheet-ok", d.Yes), 210, 84, 90, 32);
        string text = "";
        d.FormClosing += delegate { kit.Look(); text = name.Text; };
        Ask(d, this);
        Answer("open-sheet", word, new Fields { { "text", text } });
    }

    void Alert(Form owner, string id)
    {
        var d = new Dialog("", 320, 120);
        Words(d, "Discard this bag?", 20, 16, 280);
        Words(d, "You cannot undo this.", 20, 40, 280);
        string word = "Cancel";
        d.No = d.Close;
        Button cancel = Put(d, new Button { Text = "Cancel" }, 210, 74, 90, 32), discard = Put(d, new Button { Text = "Discard" }, 110, 74, 90, 32);
        cancel.Click += delegate { d.Close(); };
        discard.Click += delegate { word = "Discard"; d.Close(); };
        Ask(d, owner);
        Answer(id, word);
    }

    /// A field that must not stay empty. It says so in a dialog while the keyboard leaves it, so the one who moved the keyboard waits.
    void StrictPage(Panel p)
    {
        Words(p, "Donor id", 20, 18, 110);
        TextBox must = Field(p, new TextBox(), "donor-id", "Donor id", 140, 12, commits: false);
        must.Validating += delegate { if (must.Text.Length == 0) Alert(null, "donor-id"); };
        Words(p, "City", 20, 58, 110);
        Field(p, new TextBox(), "city", "City", 140, 52, commits: false);
    }

    void OpenPanel()
    {
        using (var d = new OpenFileDialog { Title = "Choose a donor file", Multiselect = true, InitialDirectory = Path.GetFullPath(set.Word("files")), RestoreDirectory = true })
        {
            var result = DialogResult.Cancel;
            kit.Loose(delegate { result = d.ShowDialog(this); });
            kit.Look();
            Answer("choose-file", result == DialogResult.OK ? "Open" : "Cancel", new Fields { { "paths", result == DialogResult.OK ? d.FileNames : new string[0] } });
        }
    }

    void SavePanel()
    {
        using (var d = new SaveFileDialog { Title = "Save the donor file", FileName = "donor.txt", OverwritePrompt = false, InitialDirectory = Path.GetFullPath(set.Word("files")), RestoreDirectory = true })
        {
            var result = DialogResult.Cancel;
            kit.Loose(delegate { result = d.ShowDialog(this); });
            kit.Look();
            bool saved = result == DialogResult.OK;
            if (saved) File.WriteAllText(d.FileName, "Blood type O\n");
            Answer("save-file", saved ? "Save" : "Cancel", new Fields { { "paths", saved ? new[] { d.FileName } : new string[0] }, { "saved", saved } });
        }
    }

    void OpenSecond()
    {
        if (second != null) { second.Activate(); return; }
        int[] at = set.Pair("at");
        Window w = second = new Window(Text + " second") { FormBorderStyle = set.Has("no-bar") ? FormBorderStyle.None : FormBorderStyle.FixedSingle, MaximizeBox = false, Bounds = new Rectangle(at[0] + 60, at[1] + 60, 360, 200) };
        Put(w, kit.Press("Second donate", "second-donate"), 20, 20, 150, 32);
        Field(w, new TextBox(), "second-name", "Second name", 20, 70, 240);
        w.FormClosed += delegate { second = null; };
        kit.Opened(w, delegate { Native.Fit(w.Handle, at[0] + 60, at[1] + 60, 360, 200); });
        w.Show();
    }

    void OpenPopover(Button b)
    {
        if (kit.Popover != null) { kit.Popover.Close(); return; }
        var area = new Panel { Size = new Size(200, 70), BackColor = Color.White };
        Put(area, kit.Press("Inside popover", "inside-popover"), 20, 18, 160, 32);
        var o = new ToolStripDropDown { Padding = Padding.Empty };
        o.Items.Add(new ToolStripControlHost(area) { AutoSize = false, Size = area.Size, Margin = Padding.Empty, Padding = Padding.Empty });
        kit.Follow(o);
        kit.Popover = o;
        o.Closed += delegate
        {
            kit.Popover = null;
            kit.Say("popover", "show-popover", b, false);
            Next(o.Dispose);
        };
        o.Show(b, 0, b.Height);
        kit.Say("popover", "show-popover", b, true);
        kit.Places(this);
    }

    void OpenInks()
    {
        if (inks != null) return;
        int[] at = set.Pair("at");
        Window w = inks = new Palette("Inks", 240, 130) { Location = new Point(at[0] + 40, at[1] + 380) };
        Put(w, kit.Press(new Light(), "Red ink", "red-ink"), 20, 16, 140, 32);
        w.FormClosed += delegate { inks = null; };
        kit.Opened(w, delegate { Native.Fit(w.Handle, at[0] + 40, at[1] + 380, 0, 0); });
        w.Show();
    }
}
