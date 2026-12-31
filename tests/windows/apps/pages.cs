// The pages buttons, text, choices, scroll, tabs, big, labels, changes and letter.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.Linq;
using System.Threading;
using System.Windows.Forms;

/// A colored box with a text, which stands for one thing.
sealed class Box : Panel
{
    public string Caption = "";

    public Box(string label, Color color)
    {
        BackColor = color;
        AccessibleName = label;
        AccessibleRole = AccessibleRole.Grouping;
        ResizeRedraw = true;
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        base.OnPaint(e);
        TextRenderer.DrawText(e.Graphics, Caption, Font, ClientRectangle, Color.Black, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix);
    }
}

/// Shows another picture every 30 ms.
sealed class Blinker : Control
{
    readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer { Interval = 30 };
    int step;

    public Blinker()
    {
        DoubleBuffered = true;
        timer.Tick += delegate { step++; Invalidate(); };
        timer.Start();
    }

    protected override void Dispose(bool all) { timer.Dispose(); base.Dispose(all); }

    /// The 16 fields in the middle show the number of the picture in black and white. One shade alone would come back.
    protected override void OnPaint(PaintEventArgs e)
    {
        e.Graphics.Clear(Color.Gray);
        for (int i = 0; i < 16; i++) e.Graphics.FillRectangle((step >> i / 2 & 1 ^ i % 2) != 0 ? Brushes.White : Brushes.Black, 80 + i % 4 * 20, 20 + i / 4 * 20, 20, 20);
    }
}

/// A list with a line between its items and with an item that nobody can choose. Windows Forms has neither, so this one draws them and
/// goes back when somebody takes them.
sealed class Choice : ComboBox
{
    readonly Func<int, bool> allowed;
    int last;
    public event EventHandler Chosen = delegate { };

    public Choice(string[] items, Func<int, bool> allowed)
    {
        this.allowed = allowed;
        DropDownStyle = ComboBoxStyle.DropDownList;
        DrawMode = DrawMode.OwnerDrawFixed;
        ItemHeight = 20;
        Items.AddRange(items);
        SelectedIndex = 0;
    }

    protected override void OnSelectedIndexChanged(EventArgs e)
    {
        base.OnSelectedIndexChanged(e);
        if (SelectedIndex == last) return;
        if (!allowed(SelectedIndex)) { SelectedIndex = last; return; }
        last = SelectedIndex;
        Chosen(this, e);
    }

    protected override void OnKeyDown(KeyEventArgs e)
    {
        int step = e.KeyData == Keys.Down ? 1 : e.KeyData == Keys.Up ? -1 : 0, next = SelectedIndex + step;
        while (step != 0 && next >= 0 && next < Items.Count && !allowed(next)) next += step;
        if (step != 0)
        {
            e.Handled = true;
            if (next >= 0 && next < Items.Count) SelectedIndex = next;
        }
        base.OnKeyDown(e);
    }

    protected override void OnDrawItem(DrawItemEventArgs e)
    {
        if (e.Index < 0) return;
        e.DrawBackground();
        string text = (string)Items[e.Index];
        int middle = e.Bounds.Top + e.Bounds.Height / 2;
        if (text == "") e.Graphics.DrawLine(Pens.Gray, e.Bounds.Left + 2, middle, e.Bounds.Right - 2, middle);
        TextRenderer.DrawText(e.Graphics, text, Font, e.Bounds, allowed(e.Index) ? e.ForeColor : SystemColors.GrayText, TextFormatFlags.Left | TextFormatFlags.VerticalCenter);
    }
}

sealed partial class Donor
{
    // Buttons

    void ButtonsPage(Panel p)
    {
        Put(p, kit.Press("Donate", "donate"), 20, 16, 120, 32);
        Put(p, kit.Press("Disabled", "disabled"), 150, 16, 120, 32).Enabled = false;
        AcceptButton = Put(p, kit.Press("Confirm", "confirm"), 280, 16, 120, 32);
        CheckBox pin = Put(p, Toggle(), 410, 16, 100, 32);
        kit.Press(pin, "Pin", "pin");
        kit.Watched(pin, delegate { return pin.Checked; });
        Put(p, kit.Press("Save", "save-1"), 20, 56, 120, 32);
        Put(p, kit.Press("Save", "save-2"), 150, 56, 120, 32);
        Put(p, kit.Press("\u2605", "icon", null, "Blood drop"), 280, 56, 44, 32);
        Put(p, kit.Press("Unit 7", "unit-7"), 410, 56, 100, 32);

        Box hover = Put(p, kit.Name(new Box("Hover box", ColorTranslator.FromHtml("#ffd9d6")), "hover-box"), 20, 104, 250, 70);
        // For Windows the button is a window of its own, so it stays away from the middle, where a pointer rests to see the tooltip of the box.
        Button reveal = Put(hover, kit.Press("Reveal", "reveal"), 128, 37, 120, 32);
        reveal.Visible = false;
        Hover(hover, reveal);
        // Only a pointer that rests there opens it, and no element of the app says its text before.
        var tip = new ToolTip { ShowAlways = true };
        // Before the box has its place in the window, Windows Forms ties the text to nothing. It has none yet while this event runs.
        hover.HandleCreated += delegate { Next(delegate { tip.SetToolTip(hover, "Shelf B-17"); }); };
        tip.Popup += delegate { kit.Say("tooltip", "hover-box", hover, true); };
        hover.Disposed += delegate { tip.Dispose(); };

        Box context = Put(p, kit.Name(new Box("Context box", ColorTranslator.FromHtml("#d6e6ff")) { Caption = "Context box" }, "context-box"), 280, 104, 230, 70);
        context.ContextMenuStrip = MenuOfBox();

        Words(p, "Button list", 20, 186);
        Panel list = Put(p, Scroller("button-list", "Button list"), 20, 206, 250, 110);
        Put(list, kit.Press("Near", "near"), 10, 8, 120, 32);
        Put(list, kit.Press("Far below", "far-below"), 10, 850, 120, 32);
        Put(p, kit.Press("Outside", "outside"), -400, 206, 120, 32);

        Action late = delegate
        {
            if (p.IsDisposed || p.Controls.ContainsKey("late")) return;
            Put(p, kit.Press("Late", "late"), 410, 206, 100, 32);
            kit.Say("appear", "late", p, null);
            kit.Places(this);
        };
        Put(p, kit.Press("Show later", "show-later", delegate { Kit.Later(set.Number("delay"), late); }), 280, 206, 120, 32);

        Words(p, "Hang seconds", 280, 254, 100);
        TextBox seconds = Put(p, kit.Name(new TextBox { AutoSize = false, Text = set.Number("hang").ToString(CultureInfo.InvariantCulture) }, "hang-seconds", "Hang seconds"), 380, 246, 50, 32);
        Put(p, kit.Press("Hang", "hang", delegate
        {
            double length;
            double.TryParse(seconds.Text, NumberStyles.Float, CultureInfo.InvariantCulture, out length);
            length = Math.Min(Math.Max(length, 0), 600);
            log.Note("app", "hang", new Fields { { "seconds", length } });
            Thread.Sleep((int)(length * 1000));
            log.Note("app", "hang_end", new Fields { { "seconds", length } });
        }), 440, 246, 80, 32);
    }

    /// The pointer that goes from the box to the button inside stays in the box.
    void Hover(Control hover, Control inside)
    {
        bool over = false, within = false, on = false;
        Action look = delegate
        {
            if (on == (over || within) || hover.IsDisposed) return;
            on = !on;
            inside.Visible = on;
            kit.Say(on ? "enter" : "leave", "hover-box", hover, on);
        };
        hover.MouseEnter += delegate { over = true; look(); };
        inside.MouseEnter += delegate { within = true; look(); };
        hover.MouseLeave += delegate { over = false; Next(look); };
        inside.MouseLeave += delegate { within = false; Next(look); };
    }

    static CheckBox Toggle() { return new CheckBox { Appearance = Appearance.Button, TextAlign = ContentAlignment.MiddleCenter, UseVisualStyleBackColor = true }; }

    /// A scroll area for buttons and labels.
    Panel Scroller(string id, string label)
    {
        Panel area = kit.Name(new Panel { AutoScroll = true, BorderStyle = BorderStyle.FixedSingle }, id, label);
        kit.Scrolls(area, delegate { return new[] { -area.AutoScrollPosition.X, -area.AutoScrollPosition.Y }; });
        return area;
    }

    /// A scroll area around a control that scrolls by itself. `row` is the height of one step of its scroll bar.
    Panel Around(Control inside, string id, string label, Func<int> row)
    {
        Panel area = kit.Name(new Panel { BorderStyle = BorderStyle.FixedSingle }, id, label);
        inside.Dock = DockStyle.Fill;
        area.Controls.Add(inside);
        kit.Scrolls(area, delegate { return new[] { Native.Scrolled(inside.Handle, 0), Native.Scrolled(inside.Handle, 1) * row() }; });
        return area;
    }

    // Text

    /// A field that writes "commit" when an edit ends, with the reason. `check` can put back the text from before, which it gets.
    TextBox Field(Control p, TextBox box, string id, string label, int x, int y, int width = 260, bool commits = true, Action<string> check = null)
    {
        box.AutoSize = false;
        Put(p, kit.Name(box, id, label), x, y, width, 30);
        kit.Watched(box, delegate { return box.Text; });
        string before = box.Text;
        Action<string> ended = delegate(string reason)
        {
            kit.Look();
            if (reason != "return" && box.Text == before) return;
            if (check != null) check(before);
            before = box.Text;
            kit.Say("commit", id, box, box.Text, new Fields { { "reason", reason } });
            kit.Look();
        };
        if (!commits) return box;
        box.KeyPress += delegate(object sender, KeyPressEventArgs e) { if (e.KeyChar == '\r') { e.Handled = true; ended("return"); } };
        box.LostFocus += delegate { if (!box.Disposing && !box.IsDisposed) ended("other"); };
        return box;
    }

    void TextPage(Panel p)
    {
        Func<TextBox, string, string, int, Action<string>, TextBox> row = delegate(TextBox box, string id, string label, int y, Action<string> check)
        {
            Words(p, label, 20, y + 6, 110);
            return Field(p, box, id, label, 140, y, check: check);
        };
        row(new TextBox(), "full-name", "Full name", 12, null);
        row(new TextBox { UseSystemPasswordChar = true }, "passcode", "Passcode", 46, null);
        row(new TextBox(), "search", "Search donors", 80, null);
        var amount = new TextBox { Text = "450" };
        row(amount, "amount", "Amount", 114, delegate(string before)
        {
            int number;
            if (!int.TryParse(amount.Text, NumberStyles.None, CultureInfo.InvariantCulture, out number) || number > 500) amount.Text = before;
        });
        var unit = new TextBox { Text = "A-100" };
        Label saved = null;
        row(unit, "unit-number", "Unit number", 148, delegate { saved.Text = "Saved unit: " + unit.Text; });
        saved = kit.Name(Words(p, "Saved unit: A-100", 410, 154, 220), "saved-unit");
        kit.Watched(saved, delegate { return saved.Text; });
        row(new TextBox { Text = "Cannot change", ReadOnly = true }, "read-only", "Read only", 182, null);
        row(new TextBox { Text = "Turned off", Enabled = false }, "disabled-field", "Disabled field", 216, null);
        Words(p, "Notes", 20, 256, 110);
        TextBox notes = Put(p, kit.Name(Lines(), "notes", "Notes"), 140, 256, 370, 140);
        notes.WordWrap = true;
        notes.ScrollBars = ScrollBars.Vertical;
        kit.Watched(notes, delegate { return Kit.Seen(notes); });
        notes.LostFocus += delegate { kit.Look(); };
    }

    /// A field for many lines, without a limit on its length.
    static TextBox Lines() { return new TextBox { Multiline = true, AcceptsReturn = true, AcceptsTab = true, MaxLength = 0, WordWrap = false, ScrollBars = ScrollBars.Both }; }

    // Choices

    void ChoicesPage(Panel p)
    {
        CheckBox cold = Put(p, kit.Name(new CheckBox { Text = "Refrigerated" }, "refrigerated"), 20, 16, 160, 22);
        kit.Watched(cold, delegate { return cold.Checked; });
        cold.CheckedChanged += delegate { kit.Told(cold); };

        // It goes from mixed to on, off and mixed again. Windows Forms itself would go the other way.
        CheckBox partial = Put(p, kit.Name(new CheckBox { Text = "Partial", ThreeState = true, AutoCheck = false, CheckState = CheckState.Indeterminate }, "partial"), 20, 44, 160, 22);
        kit.Watched(partial, delegate { return partial.CheckState == CheckState.Indeterminate ? "mixed" : partial.Checked ? "on" : "off"; });
        partial.Click += delegate
        {
            partial.CheckState = partial.CheckState == CheckState.Indeterminate ? CheckState.Checked : partial.Checked ? CheckState.Unchecked : CheckState.Indeterminate;
            kit.Told(partial);
        };

        Panel type = Put(p, kit.Name(new Panel { AccessibleRole = AccessibleRole.Grouping }, "blood-type", "Blood type"), 20, 76, 160, 90);
        for (int i = 0; i < 3; i++) Put(type, kit.Name(new RadioButton { Text = "Type " + "ABO"[i], Checked = i == 0 }, "type-" + "abo"[i]), 0, i * 28, 140, 22);
        Picks(type);

        Words(p, "Rh factor", 200, 18, 90);
        var rh = new Choice(new[] { "Positive", "Negative", "", "Weak D", "Unknown" }, delegate(int at) { return at != 2 && at != 4; });
        Put(p, kit.Name(rh, "rh-factor", "Rh factor"), 290, 10, 160, 30);
        kit.Watched(rh, delegate { return rh.SelectedItem; });
        rh.Chosen += delegate { kit.Told(rh); };

        Button more = Put(p, kit.Name(new Button { Text = "More" }, "more", "More actions"), 290, 46, 160, 30);
        var menu = new ContextMenuStrip();
        foreach (string word in new[] { "Print", "Export" })
        {
            string one = word;
            menu.Items.Add(word).Click += delegate { kit.Say("action", "more", more, one); };
        }
        kit.Follow(menu);
        more.Click += delegate { menu.Show(more, 0, more.Height); };
        more.Disposed += delegate { menu.Dispose(); };

        Words(p, "City", 200, 88, 90);
        var city = new ComboBox();
        city.Items.AddRange(new[] { "Austin", "Berlin", "Cairo", "Delhi", "Osaka" });
        city.SelectedIndex = 0;
        Put(p, kit.Name(city, "city", "City"), 290, 82, 160, 30);
        kit.Watched(city, delegate { return city.Text; });
        city.TextChanged += delegate { kit.Told(city); };

        Words(p, "Volume", 200, 124, 90);
        Slider(p, new TrackBar { Maximum = 500, Value = 250, LargeChange = 50, TickStyle = TickStyle.None }, "volume", "Volume", 290, 118, 200, 24);
        Words(p, "Speed", 200, 152, 90);
        Slider(p, new TrackBar { Maximum = 4, Value = 1, LargeChange = 1 }, "speed", "Speed", 290, 146, 200, 28);
        Slider(p, new TrackBar { Maximum = 100, Value = 20, LargeChange = 10, TickStyle = TickStyle.None, Orientation = Orientation.Vertical }, "level", "Level", 500, 14, 28, 150);

        Words(p, "Bags", 20, 186, 40);
        Label shown = kit.Name(Words(p, "2", 60, 186, 20), "bags-shown");
        NumericUpDown bags = Put(p, kit.Name(new NumericUpDown { Maximum = 10, Value = 2 }, "bags", "Bags"), 84, 178, 100, 30);
        kit.Watched(bags, delegate { return (int)bags.Value; });
        bags.ValueChanged += delegate { kit.Told(bags); shown.Text = ((int)bags.Value).ToString(); };

        Words(p, "Size", 200, 186, 80);
        Panel size = Put(p, kit.Name(new Panel { AccessibleRole = AccessibleRole.Grouping }, "bag-size", "Bag size"), 288, 180, 220, 28);
        string[] sizes = { "Small", "Medium", "Large" };
        for (int i = 0; i < 3; i++) Put(size, new RadioButton { Text = sizes[i], Checked = i == 0, Appearance = Appearance.Button, TextAlign = ContentAlignment.MiddleCenter }, i * 73, 0, 73, 28);
        Picks(size);

        Words(p, "Night mode", 20, 222, 80);
        CheckBox night = Put(p, kit.Name(Toggle(), "night-mode", "Night mode"), 110, 216, 50, 26);
        night.Text = "Off";
        kit.Watched(night, delegate { return night.Checked; });
        night.CheckedChanged += delegate { night.Text = night.Checked ? "On" : "Off"; kit.Told(night); };

        Words(p, "Donation date", 200, 224, 90);
        var start = new DateTime(2026, 1, 15);
        DateTimePicker day = Put(p, kit.Name(new DateTimePicker { Format = DateTimePickerFormat.Custom, CustomFormat = "yyyy-MM-dd", Value = start }, "donation-date", "Donation date"), 290, 216, 160, 30);
        kit.Watched(day, delegate { return Day(day.Value); });
        day.ValueChanged += delegate { kit.Told(day); };
        Words(p, "Next visit", 200, 254, 90);
        var visit = new MonthCalendar { MaxSelectionCount = 1, ShowToday = false, ShowTodayCircle = false };
        visit.SetDate(start);
        Put(p, kit.Name(visit, "next-visit", "Next visit"), 290, 252, 220, 160);
        kit.Watched(visit, delegate { return Day(visit.SelectionStart); });
        visit.DateChanged += delegate { kit.Told(visit); };
    }

    static string Day(DateTime day) { return day.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture); }

    /// The value of a group is the title of the radio button that is on.
    void Picks(Panel group)
    {
        RadioButton[] all = group.Controls.OfType<RadioButton>().ToArray();
        kit.Watched(group, delegate { return all.Where(delegate(RadioButton one) { return one.Checked; }).Select(delegate(RadioButton one) { return one.Text; }).FirstOrDefault() ?? ""; });
        // Each choice comes twice: once for the button that goes off, and once for the one that goes on.
        foreach (RadioButton one in all)
        {
            RadioButton radio = one;
            radio.CheckedChanged += delegate { if (radio.Checked) kit.Told(group); };
        }
    }

    void Slider(Control p, TrackBar slider, string id, string label, int x, int y, int width, int height)
    {
        slider.AutoSize = false;
        Put(p, kit.Name(slider, id, label), x, y, width, height);
        kit.Watched(slider, delegate { return slider.Value; });
        slider.ValueChanged += delegate { kit.Told(slider); };
    }

    // Scroll and tabs

    void ScrollPage(Panel p)
    {
        Panel tall = Put(p, Scroller("tall", "Tall list"), 20, 16, 220, 200);
        for (int i = 1; i <= 100; i++) Words(tall, "Line " + i, 8, (i - 1) * 24 + 3, 120);
        Panel wide = Put(p, Scroller("wide", "Wide strip"), 20, 232, 220, 80);
        for (int i = 1; i <= 40; i++) Words(wide, "Column " + i, (i - 1) * 90 + 8, 20, 80);
        Panel outer = Put(p, Scroller("outer", "Outer area"), 260, 16, 340, 296);
        Words(outer, "Outer top", 10, 8);
        Panel inner = Put(outer, Scroller("inner", "Inner area"), 20, 40, 260, 180);
        Words(inner, "Inner top", 10, 8);
        // Windows Forms gives the keyboard to the first stop of the Tab key and scrolls there, so these two are no stops.
        Put(inner, kit.Press("Corner", "corner"), 660, 750, 120, 32).TabStop = false;
        Put(outer, kit.Press("Outer end", "outer-end"), 760, 1150, 120, 32).TabStop = false;
    }

    void TabsPage(Panel p)
    {
        TabControl book = Put(p, kit.Name(new TabControl(), "tabs", "Donor tabs"), 20, 16, 480, 260);
        foreach (string word in new[] { "First", "Second", "Third" })
        {
            var one = new TabPage(word) { UseVisualStyleBackColor = true };
            Put(one, kit.Press(word + " button", word.ToLowerInvariant() + "-button"), 20, 20, 160, 32);
            if (word == "Second") Shelves(one);
            book.TabPages.Add(one);
        }
        kit.Watched(book, delegate { return book.TabPages[Math.Max(book.SelectedIndex, 0)].Text; });
        book.SelectedIndexChanged += delegate { kit.Places(this); };
    }

    /// A list box of Windows itself, whose app hears of a choice only through the message of the box.
    void Shelves(Control p)
    {
        ListBox shelves = Put(p, kit.Name(new ListBox { IntegralHeight = false }, "shelves", "Shelves"), 200, 20, 160, 80);
        shelves.Items.AddRange(new object[] { "Shelf A", "Shelf B", "Shelf C" });
        kit.Watched(shelves, delegate { return shelves.SelectedItem; });
    }

    // Big, labels and changes

    /// Exactly `count` elements: groups, each with up to 99 buttons.
    void BigPage(Panel p)
    {
        int left = (int)set.Number("count");
        int[] size = set.Pair("size");
        Panel area = Scroller("big", "Big area");
        var small = new Font(Font.FontFamily, 10, GraphicsUnit.Pixel);
        for (int g = 1, groups = (left + 99) / 100; g <= groups; g++)
        {
            Panel group = kit.Name(new Panel { AccessibleRole = AccessibleRole.Grouping, Font = small }, "group-" + g, "Group " + g);
            left--;
            for (int i = 0; i < 99 && left > 0; i++, left--)
            {
                int n = (g - 1) * 99 + i + 1;
                Put(group, kit.Press("Item " + n, "item-" + n), i % 9 * 76 + 4, i / 9 * 26 + 4, 74, 22);
            }
            Put(area, group, 0, (g - 1) * 300, 700, 296);
        }
        Put(p, area, 10, 10, size[0] - 20, size[1] - 110);
    }

    static readonly string[,] Titles =
    {
        { "arabic", "تبرع بالدم" }, { "hebrew", "תרומת דם" }, { "mixed", "Type O דם 7" }, { "japanese", "献血する" },
        { "emoji", "🩸 Donate 🩸" }, { "joined-emoji", "👩🏽‍⚕️ Nurse" }, { "flag", "🇧🇷 Brazil" },
        { "combining", "Cafe\u0301" }, { "quotes", "Say \"yes\" \\ no" }, { "two-lines", "Line one\nLine two" },
        { "long", "Very long label Very long label Very long label Very long label Very long label Very long label Very long label Very long label Very long label Very long label Very long label Very long label Very long label Very long label Very long label Very long label end" },
        { "spaces", "  Spaces  " },
    };

    void LabelsPage(Panel p)
    {
        int count = Titles.GetLength(0);
        for (int i = 0; i < count; i++) Put(p, kit.Press(Titles[i, 1], Titles[i, 0]), i % 2 == 0 ? 20 : 270, i / 2 * 40 + 16, 240, 32);
        int y = (count + 1) / 2 * 40 + 24;
        Field(p, new TextBox { Text = "מד״א", RightToLeft = RightToLeft.Yes }, "rtl-field", "שם התורם", 20, y, 240);
        CheckBox check = Put(p, kit.Name(new CheckBox { Text = "موافق", RightToLeft = RightToLeft.Yes }, "rtl-check"), 270, y, 240, 22);
        kit.Watched(check, delegate { return check.Checked; });
        check.CheckedChanged += delegate { kit.Told(check); };
        // With this layout Windows itself turns the slider around, and its own number stays the value.
        Slider(p, new TrackBar { Maximum = 100, Value = 25, TickStyle = TickStyle.None, RightToLeft = RightToLeft.Yes, RightToLeftLayout = true }, "rtl-slider", "كمية الدم", 20, y + 40, 240, 24);
        LinkLabel advice = Put(p, kit.Name(new LinkLabel { Text = "Clinic near you" }, "advice", "Advice"), 270, y + 40, 240, 24);
        advice.Links.Clear();
        advice.Links.Add(0, 6, "donor://clinic");
        advice.LinkClicked += delegate(object sender, LinkLabelLinkClickedEventArgs e) { kit.Say("press", "advice", advice, e.Link.LinkData); };
    }

    void ChangesPage(Panel p)
    {
        Button door = null;
        door = Put(p, kit.Press("Open the fridge", "door", delegate { door.Text = door.Text == "Open the fridge" ? "Close the fridge" : "Open the fridge"; }), 20, 16, 160, 32);
        Put(p, kit.Press("Still", "still"), 190, 16, 120, 32);
        Put(p, kit.Name(new Blinker(), "blinker", "Blinker"), 20, 64, 240, 120);
    }

    // Letter

    /// A text that is longer than one reply, a button that turns into another one, and a panel that floats.
    void LetterPage(Panel p)
    {
        // About 13,000 letters. The word ZEBRA77 stands once, near the end.
        IEnumerable<string> lines = Enumerable.Range(1, 130).Select(delegate(int n) { return "Line " + n + " of the letter: dear donor, thank you for the blood that you gave, and for the tea." + (n == 120 ? " The code is ZEBRA77." : ""); });
        TextBox text = kit.Name(Lines(), "letter", "Letter");
        text.BorderStyle = BorderStyle.None;
        text.Text = string.Join("\r\n", lines);
        kit.Watched(text, delegate { return Kit.Seen(text); });
        Put(p, Around(text, "letter-scroll", "Letter area", delegate { return text.Font.Height; }), 20, 60, 480, 200);

        // The size and the place stay, so only the pixels of the title tell the two apart.
        Button choice = Put(p, kit.Press("Allow", "choice"), 190, 16, 160, 32);
        Action swap = delegate
        {
            if (choice.IsDisposed) return;
            choice.Text = "Erase";
            kit.Say("appear", "choice", choice, null);
        };
        Put(p, kit.Press("Swap later", "swap-later", delegate { Kit.Later(set.Number("delay"), swap); }), 20, 16, 160, 32);
        Put(p, kit.Press("Open inks", "open-inks", OpenInks), 360, 16, 140, 32);
    }
}
