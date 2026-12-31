// A vision add-on that plays one part: eye.exe serve. The file "kind" beside it names the part, and docs/vision.md the questions and
// answers. "started" and "asked" beside it get one letter for each start and each question, and "seen" the names of its environment.
using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;

static class Eye
{
    static readonly string Here = AppDomain.CurrentDomain.BaseDirectory;

    static string Beside(string name) { return Path.Combine(Here, name); }

    // The driver reads the numbers of a PNG from its head: four bytes, the highest first.
    static int Number(byte[] png, int at) { return png[at] << 24 | png[at + 1] << 16 | png[at + 2] << 8 | png[at + 3]; }

    static Dictionary<string, object> Answer(IDictionary<string, object> ask)
    {
        byte[] png = Convert.FromBase64String((string)ask["png"]);
        string sha;
        using (SHA256 hash = SHA256.Create()) sha = BitConverter.ToString(hash.ComputeHash(png)).Replace("-", "").ToLowerInvariant();
        IDictionary<string, object> capture = (IDictionary<string, object>)ask["capture"];
        capture["screenshot"] = new Dictionary<string, object> { { "reference", "png-sha256:" + sha }, { "mime_type", "image/png" }, { "width", Number(png, 16) }, { "height", Number(png, 20) }, { "sha256", sha } };
        Dictionary<string, object> region = new Dictionary<string, object> {
            { "id", "r1" }, { "kind", "text" }, { "text", "Fake" }, { "label", null }, { "bounds", new Dictionary<string, object> { { "x", 5 }, { "y", 5 }, { "width", 10 }, { "height", 10 } } },
            { "confidence", 0.9 }, { "interactive", false }, { "parent_id", null }, { "group_id", null }, { "reading_order", 0 }
        };
        return new Dictionary<string, object> {
            { "schema", "cua.visual_regions_v1" }, { "request_id", ask["id"] }, { "capture", capture },
            { "parser", new Dictionary<string, object> { { "extension_id", "fake" }, { "extension_version", "1" }, { "model_id", "m" }, { "model_version", "1" } } },
            { "timing", new Dictionary<string, object> { { "duration_ms", 1 } } }, { "warnings", new object[0] }, { "regions", new object[] { region } }
        };
    }

    static int Main()
    {
        JavaScriptSerializer json = new JavaScriptSerializer { MaxJsonLength = int.MaxValue };
        string kind = File.ReadAllText(Beside("kind"));
        string[] names = Environment.GetEnvironmentVariables().Keys.Cast<string>().OrderBy(name => name, StringComparer.Ordinal).ToArray();
        File.WriteAllText(Beside("seen"), json.Serialize(names));
        File.AppendAllText(Beside("started"), "x");
        if (kind == "mute") Thread.Sleep(600000);
        StreamReader asks = new StreamReader(Console.OpenStandardInput(), new UTF8Encoding(false));
        StreamWriter says = new StreamWriter(Console.OpenStandardOutput(), new UTF8Encoding(false)) { AutoFlush = true, NewLine = "\n" };
        says.WriteLine("{\"ready\":true,\"warm_ms\":1,\"version\":\"0.1.0\",\"model_version\":\"0.1.0\",\"warnings\":[]}");
        string line;
        while ((line = asks.ReadLine()) != null)
        {
            File.AppendAllText(Beside("asked"), "x");
            if (kind == "crash_once" && new FileInfo(Beside("asked")).Length == 1) Environment.Exit(9);
            if (kind == "silent") Thread.Sleep(600000);
            says.WriteLine(json.Serialize(Answer((IDictionary<string, object>)json.DeserializeObject(line))));
        }
        return 0;
    }
}
