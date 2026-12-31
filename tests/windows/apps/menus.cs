// The menu bar and the context menu.
using System;
using System.Diagnostics;
using System.Linq;
using System.Windows.Forms;

sealed partial class Donor
{
    ToolStripMenuItem Item(string title, string[] path, Keys keys = Keys.None, Action run = null, bool on = true)
    {
        var item = new ToolStripMenuItem(title) { ShortcutKeys = keys, Enabled = on };
        item.Click += delegate { Pick(item, path, run, item.CheckOnClick ? (object)item.Checked : null); };
        return item;
    }

    void Pick(ToolStripMenuItem item, string[] above, Action run, object value)
    {
        string[] path = above.Concat(new[] { item.Text }).ToArray();
        log.Note("menu", "pick", new Fields { { "path", path }, { "index", item.Owner.Items.IndexOf(item) }, { "value", value } });
        status.Text = "pick " + string.Join(" > ", path);
        // At once, as in a crash.
        if (item.Text == set.Word("crash")) Process.GetCurrentProcess().Kill();
        if (run != null) Next(run);
    }

    void Tells(ToolStripDropDown menu, string title)
    {
        menu.Opened += delegate { log.Note("menu", "open", new Fields { { "menu", title } }); };
        menu.Closed += delegate { log.Note("menu", "close", new Fields { { "menu", title } }); };
        kit.Follow(menu);
    }

    ToolStripMenuItem Submenu(string title, params ToolStripItem[] items)
    {
        var holder = new ToolStripMenuItem(title);
        holder.DropDownItems.AddRange(items);
        Tells(holder.DropDown, title);
        return holder;
    }

    static ToolStripSeparator Line() { return new ToolStripSeparator(); }

    /// Cut, Copy and Paste work on the field with the focus. Windows Forms remembers it also while the app is behind.
    Action Edit(Action<TextBox> work)
    {
        return delegate
        {
            Control at = ActiveControl;
            while (at is ContainerControl) at = ((ContainerControl)at).ActiveControl;
            var box = at as TextBox;
            if (box != null) work(box);
        };
    }

    /// 0xF020 and 0xF030 are the commands of the two buttons in the title bar.
    void Command(int what) { Native.PostMessageW(Handle, 0x112, new IntPtr(what), IntPtr.Zero); }

    MenuStrip MenuBar()
    {
        const Keys control = Keys.Control, shift = Keys.Shift, alt = Keys.Alt;
        string[] file = { "File" }, edit = { "Edit" }, blood = { "Blood" }, a = { "Blood", "Type", "A" }, o = { "Blood", "Type", "O" }, recent = { "Blood", "Recent Bags" }, view = { "Page" }, window = { "Window" };
        ToolStripMenuItem cold = Item("Keep Cold", blood, control | Keys.K);
        cold.Checked = cold.CheckOnClick = true;
        // Filled only when it opens. Without any item it would not open at all.
        ToolStripMenuItem bags = Submenu("Recent Bags", new ToolStripMenuItem("(empty)") { Enabled = false });
        bags.DropDownOpening += delegate
        {
            if (bags.DropDownItems.Count > 1) return;
            bags.DropDownItems.Clear();
            bags.DropDownItems.AddRange(new ToolStripItem[] { Item("Bag 41", recent), Item("Bag 42", recent) });
        };
        ToolStripItem[] pages = Pages.Select(delegate(string name, int i)
        {
            return (ToolStripItem)Item(Large(name), view, i < 9 ? alt | (Keys.D1 + i) : Keys.None, delegate { OpenPage(name); });
        }).ToArray();
        var bar = new MenuStrip { Dock = DockStyle.Top };
        bar.Items.AddRange(new ToolStripItem[]
        {
            Submenu("File", Item("New Bag", file, control | Keys.N), Item("Open…", file, control | Keys.O, OpenPanel), Item("Save", file, control | Keys.S), Item("Save As…", file, control | shift | Keys.S, SavePanel), Line(), Item("Close Bag", file, control | Keys.W), Item("Close All Bags", file, control | alt | Keys.W), Line(), Item("Quit Donor", file, control | Keys.Q, Quit)),
            Submenu("Edit", Item("Cut", edit, Keys.None, Edit(delegate(TextBox box) { box.Cut(); })), Item("Copy", edit, Keys.None, Edit(delegate(TextBox box) { box.Copy(); })), Item("Paste", edit, Keys.None, Edit(delegate(TextBox box) { box.Paste(); }))),
            Submenu("Blood", cold, Item("Out of Stock", blood, on: false), Line(), Submenu("Type", Submenu("A", Item("Positive", a, control | Keys.D1), Item("Negative", a, control | Keys.D2)), Submenu("O", Item("Positive", o), Item("Negative", o, on: false))), bags, Line(), Item("Sync", blood), Item("Sync", blood)),
            Submenu("Page", pages),
            Submenu("Window", Item("Minimize", window, control | Keys.M, delegate { Command(0xF020); }), Item("Zoom", window, Keys.None, delegate { Command(0xF030); })),
            Submenu("Help", Item("Donor Help", new[] { "Help" }, control | shift | Keys.OemQuestion)),
        });
        return bar;
    }

    void Quit()
    {
        log.Note("app", "quit", null);
        ending = true;
        Environment.Exit(0);
    }

    ContextMenuStrip MenuOfBox()
    {
        var menu = new ContextMenuStrip();
        string[] none = { }, send = { "Send To" };
        menu.Items.AddRange(new ToolStripItem[] { Item("Copy Label", none), Item("Move to Fridge", none), Item("Locked", none, on: false), Line(), Submenu("Send To", Item("Clinic", send), Item("Lab", send)) });
        Tells(menu, "Context");
        return menu;
    }
}
