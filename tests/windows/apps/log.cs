// What both test apps share: the log that the tests read, and the flags. tests/apps/README.md has the form of both.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.AccessControl;
using System.Text;
using System.Threading;

/// The members of one line, in their order. A member without a value stays out.
public sealed class Fields : IEnumerable
{
    readonly List<KeyValuePair<string, object>> all = new List<KeyValuePair<string, object>>();

    public Fields Add(string name, object value)
    {
        if (value == null) return this;
        int at = all.FindIndex(delegate(KeyValuePair<string, object> one) { return one.Key == name; });
        var item = new KeyValuePair<string, object>(name, value);
        if (at < 0) all.Add(item); else all[at] = item;
        return this;
    }

    public Fields Add(Fields more)
    {
        if (more != null) foreach (KeyValuePair<string, object> one in more.all) Add(one.Key, one.Value);
        return this;
    }

    public IEnumerator GetEnumerator() { return all.GetEnumerator(); }
}

public static class Json
{
    public static string Text(object value)
    {
        var to = new StringBuilder();
        Write(to, value);
        return to.ToString();
    }

    public static void Write(StringBuilder to, object value)
    {
        if (value == null) to.Append("null");
        else if (value is string) Quote(to, (string)value);
        else if (value is bool) to.Append((bool)value ? "true" : "false");
        else if (value is Fields)
        {
            string before = "{";
            foreach (KeyValuePair<string, object> one in (Fields)value)
            {
                to.Append(before);
                Quote(to, one.Key);
                to.Append(": ");
                Write(to, one.Value);
                before = ", ";
            }
            to.Append(before == "{" ? "{}" : "}");
        }
        else if (value is IEnumerable)
        {
            string before = "[";
            foreach (object one in (IEnumerable)value)
            {
                to.Append(before);
                Write(to, one);
                before = ", ";
            }
            to.Append(before == "[" ? "[]" : "]");
        }
        else to.Append(Convert.ToString(value, CultureInfo.InvariantCulture));
    }

    /// A driver that types an emoji one half at a time sends halves, and UTF-8 has no form for one. The log writes U+FFFD for it.
    static void Quote(StringBuilder to, string text)
    {
        to.Append('"');
        for (int i = 0; i < text.Length; i++)
        {
            char c = text[i];
            if (c == '"' || c == '\\') to.Append('\\').Append(c);
            else if (c == '\n') to.Append("\\n");
            else if (c == '\r') to.Append("\\r");
            else if (c == '\t') to.Append("\\t");
            else if (c < ' ') to.Append("\\u").Append(((int)c).ToString("x4"));
            else if (char.IsHighSurrogate(c) && i + 1 < text.Length && char.IsLowSurrogate(text[i + 1])) to.Append(c).Append(text[++i]);
            else to.Append(char.IsSurrogate(c) ? '\uFFFD' : c);
        }
        to.Append('"');
    }
}

/// One JSON object on each line. The file opens for each line, so a test may delete it between two steps.
public sealed class Log
{
    readonly string path, app;
    readonly int pid = Process.GetCurrentProcess().Id;
    int seq;
    public Func<bool> Active = delegate { return false; };

    public Log(string path, string app) { this.path = path; this.app = app; }

    [DllImport("kernel32.dll")]
    static extern void GetSystemTimePreciseAsFileTime(out long time);

    public void Note(string kind, string name, Fields more)
    {
        long time;
        GetSystemTimePreciseAsFileTime(out time);
        var line = new Fields { { "seq", ++seq }, { "time_ms", (time - 116444736000000000L) / 10000 }, { "app", app }, { "pid", pid }, { "active", Active() }, { "kind", kind }, { "event", name } };
        byte[] data = new UTF8Encoding(false).GetBytes(Json.Text(line.Add(more)) + "\n");
        for (int tries = 0; ; tries++)
        {
            try
            {
                // With this right alone, Windows adds each line at the end, also when two apps write into the same file.
                using (var file = new FileStream(path, FileMode.Append, FileSystemRights.AppendData, FileShare.ReadWrite | FileShare.Delete, data.Length + 1, FileOptions.None))
                    file.Write(data, 0, data.Length);
                return;
            }
            catch (Exception e)
            {
                if (!(e is IOException || e is UnauthorizedAccessException)) throw;
                if (tries < 20) { Thread.Sleep(5); continue; }
                Console.Error.WriteLine("cannot write the log " + path + ": " + e.Message);
                Environment.Exit(3);
            }
        }
    }
}

/// Reads `--name value`, `--name=value` and `--switch`. A value has the type of the one that counts when the flag is absent.
/// A wrong flag ends the app with code 2.
public sealed class Flags
{
    readonly Dictionary<string, object> values = new Dictionary<string, object>();
    public readonly List<string> Open = new List<string>();

    /// The flags that both apps have.
    public Flags(string name, int width, int height, int left, int top)
    {
        values["log"] = Path.Combine(Path.GetTempPath(), "blood-drive-" + name.ToLowerInvariant() + ".log");
        values["title"] = name;
        values["at"] = new double[] { left, top };
        values["size"] = new double[] { width, height };
    }

    public object this[string name] { set { values[name] = value; } }
    public string Word(string name) { return (string)values[name]; }
    public double Number(string name) { return (double)values[name]; }
    public bool Has(string name) { return (bool)values[name]; }
    public int[] Pair(string name) { return Array.ConvertAll((double[])values[name], delegate(double one) { return (int)one; }); }

    public static void Stop(string why)
    {
        Console.Error.WriteLine(why);
        Environment.Exit(2);
    }

    /// With `files`, a word without dashes is a file to open.
    public Flags Read(string[] words, bool files)
    {
        for (int i = 0; i < words.Length; i++)
        {
            string word = words[i];
            if (!word.StartsWith("--"))
            {
                if (!files) Stop("unexpected word: " + word);
                Open.Add(word);
                continue;
            }
            int equals = word.IndexOf('=');
            string name = equals < 0 ? word.Substring(2) : word.Substring(2, equals - 2);
            if (!values.ContainsKey(name)) Stop("unknown flag: --" + name);
            object kind = values[name];
            if (kind is bool) { values[name] = true; continue; }
            if (equals < 0 && i + 1 == words.Length) Stop("--" + name + " needs a value");
            string text = equals < 0 ? words[++i] : word.Substring(equals + 1);
            if (kind is string) { values[name] = text; continue; }
            string[] parts = text.Split(',');
            var numbers = new double[parts.Length];
            for (int n = 0; n < parts.Length; n++)
                if (!double.TryParse(parts[n], NumberStyles.Float, CultureInfo.InvariantCulture, out numbers[n])) Stop("--" + name + " must be a number, not " + text);
            if (parts.Length != (kind is double ? 1 : 2)) Stop("--" + name + (kind is double ? " must be one number, not " : " must be two numbers with a comma, not ") + text);
            values[name] = kind is double ? (object)numbers[0] : numbers;
        }
        return this;
    }
}
