// One plain window that a test moves around: board.exe TITLE X,Y WIDTH,HEIGHT #COLOR. It writes "window ID" first, "down X Y" for each
// press, and "ok" after each line that it read: move X,Y | front | minimize | restore | close | topmost.
using System;
using System.Drawing;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

sealed class Board : Form
{
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int width, int height, uint how);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr window, int how);

    static int[] Pair(string words) { return words.Split(',').Select(int.Parse).ToArray(); }

    static void Say(string line) { lock (Console.Out) { Console.Out.WriteLine(line); Console.Out.Flush(); } }

    Board(string[] words)
    {
        int[] at = Pair(words[1]), size = Pair(words[2]);
        Text = words[0];
        FormBorderStyle = FormBorderStyle.None;
        AutoScaleMode = AutoScaleMode.None;
        StartPosition = FormStartPosition.Manual;
        Bounds = new Rectangle(at[0], at[1], size[0], size[1]);
        BackColor = ColorTranslator.FromHtml(words[3]);
        MouseDown += delegate(object sender, MouseEventArgs e) { Say("down " + e.X + " " + e.Y); };
        Shown += delegate
        {
            // The app of a person that came last lies in front, and Windows lets a program without input not say so.
            Raise();
            Say("window " + Handle.ToInt64());
            new Thread(Listen) { IsBackground = true }.Start();
        };
    }

    void Raise()
    {
        // In front of all, and then no longer above all others. SWP_NOSIZE, SWP_NOMOVE and SWP_NOACTIVATE.
        foreach (int place in new[] { -1, -2 }) SetWindowPos(Handle, new IntPtr(place), 0, 0, 0, 0, 0x13);
    }

    void Listen()
    {
        string line;
        while ((line = Console.In.ReadLine()) != null)
        {
            string said = line;
            Invoke(new Action(delegate { Obey(said.Split(' ')); }));
            Say("ok");
        }
        Environment.Exit(0);
    }

    void Obey(string[] words)
    {
        switch (words[0])
        {
            case "move": int[] at = Pair(words[1]); SetWindowPos(Handle, IntPtr.Zero, at[0], at[1], 0, 0, 0x15); break;
            case "front": Raise(); break;
            case "topmost": SetWindowPos(Handle, new IntPtr(-1), 0, 0, 0, 0, 0x13); break;
            // SW_SHOWMINNOACTIVE and SW_SHOWNOACTIVATE
            case "minimize": ShowWindow(Handle, 7); break;
            case "restore": ShowWindow(Handle, 4); Raise(); break;
            case "close": Hide(); break;
        }
    }

    [STAThread]
    static void Main(string[] words)
    {
        Application.EnableVisualStyles();
        Application.Run(new Board(words));
    }
}
