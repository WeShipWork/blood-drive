// An app of WPF: the controls that agents meet in such apps, all in one window. WPF draws its controls itself and hears no message of
// another program, so this app shows what UI Automation can do alone, and what needs the person's pointer.
using System;
using System.Collections.Generic;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Runtime.Versioning;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Data;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;

[assembly: AssemblyTitle("Kit")]
[assembly: AssemblyProduct("Kit")]
[assembly: TargetFramework(".NETFramework,Version=v4.8")]

sealed class Person { public string Name { get; set; } public int Bags { get; set; } }

sealed class Kit : Window
{
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr window, int what, out Edges to, int size);
    struct Edges { public int Left, Top, Right, Low; }

    readonly Log log;
    readonly Dictionary<string, FrameworkElement> named = new Dictionary<string, FrameworkElement>();

    Kit(Flags set)
    {
        Title = set.Word("title");
        log = new Log(set.Word("log"), Title);
        log.Active = delegate { return IsActive; };
        int[] at = set.Pair("at"), size = set.Pair("size");
        WindowStartupLocation = WindowStartupLocation.Manual;
        Left = at[0]; Top = at[1]; Width = size[0]; Height = size[1];
        ShowActivated = false;
        FontSize = 13;
        Background = Brushes.WhiteSmoke;
        var whole = new DockPanel();
        whole.Children.Add(Docked(Bar(), Dock.Top));
        var columns = new UniformGrid { Columns = 2, Margin = new Thickness(8) };
        columns.Children.Add(Controls());
        columns.Children.Add(Lists());
        whole.Children.Add(columns);
        Content = whole;
        ContentRendered += delegate { Dispatcher.BeginInvoke(DispatcherPriority.ApplicationIdle, new Action(Places)); };
        PreviewMouseDown += delegate(object from, MouseButtonEventArgs e) { Pointer("down", e); };
        PreviewMouseUp += delegate(object from, MouseButtonEventArgs e) { Pointer("up", e); };
        PreviewMouseWheel += delegate(object from, MouseWheelEventArgs e) { log.Note("raw", "scroll", new Fields { { "dy", e.Delta / 120.0 } }); };
        PreviewKeyDown += delegate(object from, KeyEventArgs e) { log.Note("raw", "key", new Fields { { "key", (e.Key == Key.System ? e.SystemKey : e.Key).ToString() }, { "held", Keyboard.Modifiers.ToString() } }); };
        Closed += delegate { log.Note("effect", "closed", new Fields { { "window", Title } }); };
        log.Note("app", "ready", null);
    }

    static UIElement Docked(UIElement one, Dock where) { DockPanel.SetDock(one, where); return one; }

    /// The frame that the person sees, in pixels.
    Edges Frame()
    {
        Edges frame;
        DwmGetWindowAttribute(new WindowInteropHelper(this).Handle, 9, out frame, 16);
        return frame;
    }

    void Pointer(string name, MouseButtonEventArgs e)
    {
        Point on = PointToScreen(e.GetPosition(this));
        Edges frame = Frame();
        log.Note("raw", name, new Fields { { "button", e.ChangedButton.ToString().ToLowerInvariant() }, { "count", e.ClickCount }, { "x", on.X - frame.Left }, { "y", on.Y - frame.Top } });
    }

    void Places()
    {
        Edges frame = Frame();
        var all = new Fields();
        foreach (KeyValuePair<string, FrameworkElement> one in named)
        {
            if (!one.Value.IsVisible) continue;
            Point left = one.Value.PointToScreen(new Point(0, 0)), right = one.Value.PointToScreen(new Point(one.Value.ActualWidth, one.Value.ActualHeight));
            all.Add(one.Key, new double[] { Math.Round(left.X - frame.Left), Math.Round(left.Y - frame.Top), Math.Round(right.X - left.X), Math.Round(right.Y - left.Y) });
        }
        log.Note("app", "places", new Fields { { "controls", all } });
    }

    T Named<T>(T one, string id, string label) where T : FrameworkElement
    {
        AutomationProperties.SetAutomationId(one, id);
        if (label != null) AutomationProperties.SetName(one, label);
        named[id] = one;
        one.Margin = new Thickness(3);
        return one;
    }

    void Changed(string control, object value) { log.Note("effect", "change", new Fields { { "control", control }, { "value", value } }); }

    void Pressed(string control) { log.Note("effect", "press", new Fields { { "control", control } }); }

    MenuItem Item(string name, params MenuItem[] below)
    {
        var item = new MenuItem { Header = name };
        foreach (MenuItem one in below) item.Items.Add(one);
        if (below.Length == 0) item.Click += delegate { log.Note("effect", "menu", new Fields { { "item", name }, { "on", item.IsCheckable ? (object)item.IsChecked : null } }); };
        return item;
    }

    Menu Bar()
    {
        MenuItem flow = Item("Show Flow"), late = Item("Recent");
        flow.IsCheckable = true;
        // Many apps fill a menu only when it opens.
        late.Items.Add(new MenuItem { Header = "(empty)" });
        late.SubmenuOpened += delegate { late.Items.Clear(); late.Items.Add(Item("Bag 41")); };
        MenuItem off = Item("Not Now");
        off.IsEnabled = false;
        var bar = new Menu();
        foreach (MenuItem one in new[] { Item("File", Item("Open Bag"), late, Item("Quit")), Item("View", flow, off) }) bar.Items.Add(one);
        return Named(bar, "bar", null);
    }

    StackPanel Controls()
    {
        var page = new StackPanel();
        Button give = Named(new Button { Content = "Give Blood" }, "give", null);
        give.Click += delegate { Pressed("give"); };
        page.Children.Add(give);
        var more = Named(new Button { Content = "Ask" }, "ask", null);
        more.Click += delegate { log.Note("effect", "answer", new Fields { { "value", MessageBox.Show(this, "Send the bag?", "Question", MessageBoxButton.YesNo).ToString() } }); };
        page.Children.Add(more);
        CheckBox agree = Named(new CheckBox { Content = "I agree" }, "agree", null);
        // UI Automation turns a box over without the event Click.
        agree.Checked += delegate { Changed("agree", true); };
        agree.Unchecked += delegate { Changed("agree", false); };
        page.Children.Add(agree);
        foreach (string kind in new[] { "Whole", "Plasma" })
        {
            string id = kind.ToLowerInvariant();
            RadioButton one = Named(new RadioButton { Content = kind, GroupName = "kind" }, id, null);
            one.Checked += delegate { Changed(id, true); };
            page.Children.Add(one);
        }
        TextBox name = Named(new TextBox(), "name", "Full name");
        name.TextChanged += delegate { Changed("name", name.Text); };
        page.Children.Add(name);
        PasswordBox secret = Named(new PasswordBox(), "secret", "Secret");
        secret.PasswordChanged += delegate { Changed("secret", secret.Password); };
        page.Children.Add(secret);
        RichTextBox notes = Named(new RichTextBox { Height = 50 }, "notes", "Notes");
        notes.TextChanged += delegate { Changed("notes", new System.Windows.Documents.TextRange(notes.Document.ContentStart, notes.Document.ContentEnd).Text.TrimEnd('\r', '\n')); };
        page.Children.Add(notes);
        ComboBox group = Named(new ComboBox { ItemsSource = new[] { "A", "B", "AB", "0" }, SelectedIndex = 0 }, "group", "Blood group");
        group.SelectionChanged += delegate { Changed("group", group.SelectedItem); };
        page.Children.Add(group);
        Slider liters = Named(new Slider { Maximum = 100, SmallChange = 1, LargeChange = 10 }, "liters", "Liters");
        liters.ValueChanged += delegate { Changed("liters", Math.Round(liters.Value, 2)); };
        page.Children.Add(liters);
        DatePicker day = Named(new DatePicker { SelectedDate = new DateTime(2026, 1, 2) }, "day", "Day");
        day.SelectedDateChanged += delegate { Changed("day", day.SelectedDate.Value.ToString("yyyy-MM-dd")); };
        page.Children.Add(day);
        Border field = Named(new Border { Height = 60, Background = Brushes.MistyRose, Child = new TextBlock { Text = "A drawing" } }, "field", "Drawing");
        field.MouseLeftButtonUp += delegate { Pressed("field"); };
        page.Children.Add(field);
        return page;
    }

    UIElement Lists()
    {
        var page = new TabControl();
        Named(page, "tabs", null);
        var donors = new List<Person>();
        for (int i = 1; i <= 200; i++) donors.Add(new Person { Name = "Donor " + i.ToString("000"), Bags = i % 7 });
        ListView table = Named(new ListView { ItemsSource = donors }, "donors", "Donors");
        table.View = new GridView { Columns = { new GridViewColumn { Header = "Name", Width = 120, DisplayMemberBinding = new Binding("Name") }, new GridViewColumn { Header = "Bags", Width = 60, DisplayMemberBinding = new Binding("Bags") } } };
        table.ItemContainerStyle = new Style(typeof(ListViewItem));
        table.ItemContainerStyle.Setters.Add(new Setter(AutomationProperties.NameProperty, new Binding("Name")));
        table.SelectionChanged += delegate { if (table.SelectedIndex >= 0) Changed("donors", table.SelectedIndex); };
        table.AddHandler(ScrollViewer.ScrollChangedEvent, new ScrollChangedEventHandler(delegate(object from, ScrollChangedEventArgs e) { if (e.VerticalChange != 0) log.Note("effect", "scrolled", new Fields { { "control", "donors" }, { "to", Math.Round(e.VerticalOffset, 1) } }); }));
        page.Items.Add(new TabItem { Header = "List", Content = table });
        var tree = Named(new TreeView(), "tree", "Clinics");
        foreach (string city in new[] { "Oslo", "Lima" })
        {
            string here = city;
            var branch = new TreeViewItem { Header = city };
            branch.Items.Add(new TreeViewItem { Header = city + " North" });
            branch.Expanded += delegate { log.Note("effect", "expanded", new Fields { { "item", here } }); };
            tree.Items.Add(branch);
        }
        tree.SelectedItemChanged += delegate { Changed("tree", ((TreeViewItem)tree.SelectedItem).Header); };
        page.Items.Add(new TabItem { Header = "Tree", Content = tree });
        page.SelectionChanged += delegate(object from, SelectionChangedEventArgs e) { if (e.OriginalSource == page) Changed("tabs", ((TabItem)page.SelectedItem).Header); };
        return page;
    }

    [STAThread]
    static void Main(string[] words)
    {
        new Application().Run(new Kit(new Flags("Kit", 760, 620, 120, 90).Read(words, false)));
    }
}
