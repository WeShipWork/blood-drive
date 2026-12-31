// The pages table, outline and drag.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Windows.Forms;

sealed partial class Donor
{
    void TablePage(Panel p)
    {
        string[] kinds = { "A", "B", "AB", "O" }, keys = { "name", "type", "units" };
        List<string[]> rows = Enumerable.Range(1, 500).Select(delegate(int n) { return new[] { "Donor " + n.ToString("000"), kinds[(n - 1) % 4], (n % 7).ToString() }; }).ToList();
        var view = kit.Name(new ListView { View = View.Details, FullRowSelect = true, LabelEdit = true, HideSelection = false, BorderStyle = BorderStyle.None }, "donors", "Donors");
        view.Columns.Add("Name", 220);
        view.Columns.Add("Type", 80);
        view.Columns.Add("Units", 80);
        view.Items.AddRange(rows.Select(delegate(string[] row) { return new ListViewItem(row); }).ToArray());

        int sorted = -1;
        bool up = true;
        view.ColumnClick += delegate(object sender, ColumnClickEventArgs e)
        {
            up = sorted != e.Column || !up;
            sorted = e.Column;
            Comparison<string[]> order = delegate(string[] a, string[] b)
            {
                int first = string.CompareOrdinal(a[e.Column], b[e.Column]);
                return (first != 0 ? first : string.CompareOrdinal(a[0], b[0])) * (up ? 1 : -1);
            };
            rows.Sort(order);
            // The rows get new texts, and the chosen places stay.
            view.BeginUpdate();
            for (int i = 0; i < rows.Count; i++) for (int c = 0; c < 3; c++) view.Items[i].SubItems[c].Text = rows[i][c];
            view.EndUpdate();
            kit.Say("sort", "donors", view, keys[e.Column], new Fields { { "ascending", up } });
        };
        // The field for the new name is a window that exists only for this time.
        view.BeforeLabelEdit += delegate { kit.AttachInside(view); };
        view.AfterLabelEdit += delegate(object sender, LabelEditEventArgs e)
        {
            // Without a new text Windows says nothing about how the edit ended.
            if (e.Label == null) return;
            string old = rows[e.Item][0];
            rows[e.Item][0] = e.Label;
            kit.Say(old == e.Label ? "commit" : "rename", "donors", view, e.Label, new Fields { { "row", e.Item }, { "old", old }, { "reason", "return" } });
        };
        Point pressed = Point.Empty;
        view.MouseDown += delegate(object sender, MouseEventArgs e) { pressed = e.Location; };
        view.ItemActivate += delegate
        {
            ListViewHitTestInfo hit = view.HitTest(pressed);
            int column = hit.Item == null || hit.Item != view.FocusedItem ? 0 : hit.Item.SubItems.IndexOf(hit.SubItem);
            kit.Say("double_click", "donors", view, null, new Fields { { "row", view.FocusedItem.Index }, { "column", column } });
        };
        kit.Watched(view, delegate { return view.IsHandleCreated ? view.SelectedIndices.Cast<int>().ToArray() : new int[0]; });
        Put(p, Around(view, "donors-area", "Donors area", delegate { return view.GetItemRect(0).Height; }), 20, 16, 440, 400);
    }

    void OutlinePage(Panel p)
    {
        TreeView view = kit.Name(new TreeView { HideSelection = false, BorderStyle = BorderStyle.None }, "storage", "Storage");
        for (int r = 1; r <= 3; r++)
        {
            TreeNode room = view.Nodes.Add("Room " + r);
            for (int s = 1; s <= 4; s++)
            {
                TreeNode shelf = room.Nodes.Add("Shelf " + r + "." + s);
                for (int b = 1; b <= 5; b++) shelf.Nodes.Add("Bag " + r + "." + s + "." + b);
            }
        }
        view.Nodes[0].Expand();
        kit.Watched(view, delegate { return view.SelectedNode == null ? "" : view.SelectedNode.Text; });
        Put(p, Around(view, "storage-area", "Storage area", delegate { return view.ItemHeight; }), 20, 16, 440, 400);
        // The tree can tell the first room as open when it gets its window, and nobody opened that one.
        bool made = false;
        view.HandleCreated += delegate { Kit.Later(0, delegate { made = true; }); };
        view.AfterExpand += delegate(object sender, TreeViewEventArgs e) { if (made) kit.Say("expand", "storage", view, e.Node.Text); };
        view.AfterCollapse += delegate(object sender, TreeViewEventArgs e) { if (made) kit.Say("collapse", "storage", view, e.Node.Text); };
    }

    // Drag

    const string Bag = "application/x-blood-bag";

    void DragPage(Panel p)
    {
        var lists = new Dictionary<string, ListBox>();
        ShelfOf(p, lists, "shelf", "Shelf", new[] { "Bag A", "Bag B", "Bag C", "Bag D", "Bag E" }, 20);
        ShelfOf(p, lists, "fridge", "Fridge", new[] { "Bag Z" }, 270);

        string card = Path.Combine(Path.GetFullPath(set.Word("files")), "donor-card.txt");
        if (!File.Exists(card)) File.WriteAllText(card, "Blood type O\n");
        Box source = Put(p, kit.Name(new Box("Donor card", ColorTranslator.FromHtml("#ffe5c2")) { Caption = "donor-card.txt" }, "file-source"), 20, 236, 220, 60);
        Pulls(source, delegate { return true; }, delegate
        {
            kit.Say("drag_start", "file-source", source, card);
            DragDropEffects end = source.DoDragDrop(new DataObject(DataFormats.FileDrop, new[] { card }), DragDropEffects.Copy);
            kit.Say("drag_end", "file-source", source, end == DragDropEffects.Copy ? "copied" : "none");
        });

        var paths = new string[0];
        Box drop = Put(p, kit.Name(new Box("File drop", ColorTranslator.FromHtml("#d5f2d9")) { Caption = "Drop a file here", AllowDrop = true }, "file-drop"), 270, 236, 220, 100);
        drop.DragOver += delegate(object sender, DragEventArgs e) { e.Effect = e.Data.GetDataPresent(DataFormats.FileDrop) ? e.AllowedEffect & DragDropEffects.Copy : DragDropEffects.None; };
        drop.DragDrop += delegate(object sender, DragEventArgs e)
        {
            paths = (string[])e.Data.GetData(DataFormats.FileDrop);
            drop.Caption = string.Join("\n", new[] { "Drop a file here" }.Concat(paths.Select(Path.GetFileName)));
            drop.Invalidate();
            kit.Look();
            kit.Say("drop", "file-drop", drop, paths);
        };
        kit.Watched(drop, delegate { return paths; });
    }

    /// Starts `drag` when the mouse is pulled away with the left button down.
    void Pulls(Control control, Func<Point, bool> can, Action drag)
    {
        Rectangle still = Rectangle.Empty;
        control.MouseDown += delegate(object sender, MouseEventArgs e)
        {
            Size size = SystemInformation.DragSize;
            still = e.Button == MouseButtons.Left && can(e.Location) ? new Rectangle(e.X - size.Width / 2, e.Y - size.Height / 2, size.Width, size.Height) : Rectangle.Empty;
        };
        control.MouseUp += delegate { still = Rectangle.Empty; };
        control.MouseMove += delegate(object sender, MouseEventArgs e)
        {
            if (e.Button != MouseButtons.Left || still.IsEmpty || still.Contains(e.Location)) return;
            still = Rectangle.Empty;
            kit.Loose(drag);
        };
    }

    void ShelfOf(Panel p, Dictionary<string, ListBox> lists, string id, string label, string[] items, int x)
    {
        ListBox view = kit.Name(new ListBox { IntegralHeight = false, BorderStyle = BorderStyle.None, AllowDrop = true, DrawMode = DrawMode.OwnerDrawFixed, ItemHeight = 24 }, id, label);
        view.DrawItem += delegate(object sender, DrawItemEventArgs e)
        {
            e.DrawBackground();
            if (e.Index >= 0) TextRenderer.DrawText(e.Graphics, (string)view.Items[e.Index], view.Font, e.Bounds, e.ForeColor, TextFormatFlags.Left | TextFormatFlags.VerticalCenter);
        };
        view.Items.AddRange(items);
        lists[id] = view;
        string bag = null;
        Func<Point, bool> take = delegate(Point at)
        {
            int row = view.IndexFromPoint(at);
            bag = row < 0 ? null : (string)view.Items[row];
            return bag != null;
        };
        Pulls(view, take, delegate
        {
            string name = bag;
            kit.Say("drag_start", id, view, new[] { name });
            var data = new DataObject();
            data.SetData(Bag, name);
            DragDropEffects end = view.DoDragDrop(data, DragDropEffects.Move);
            kit.Say("drag_end", id, view, end == DragDropEffects.Move ? "moved" : "none");
        });
        view.DragOver += delegate(object sender, DragEventArgs e) { e.Effect = e.Data.GetDataPresent(Bag) ? DragDropEffects.Move : DragDropEffects.None; };
        view.DragDrop += delegate(object sender, DragEventArgs e)
        {
            var name = (string)e.Data.GetData(Bag);
            string home = lists.First(delegate(KeyValuePair<string, ListBox> one) { return one.Value.Items.Contains(name); }).Key;
            int row = Math.Min(view.TopIndex + (view.PointToClient(new Point(e.X, e.Y)).Y + view.ItemHeight / 2) / view.ItemHeight, view.Items.Count), old = lists[home].Items.IndexOf(name);
            if (home == id && old < row) row--;
            lists[home].Items.RemoveAt(old);
            view.Items.Insert(row, name);
            kit.Look();
            kit.Say("drop", id, view, name, new Fields { { "from", home }, { "row", row } });
        };
        // Only the drop above changes the rows, and a list does not tell that.
        kit.Watched(view, delegate { return view.Items.Cast<string>().ToArray(); }, false);
        Put(p, Around(view, id + "-area", label + " area", delegate { return view.ItemHeight; }), x, 16, 220, 200);
    }
}
