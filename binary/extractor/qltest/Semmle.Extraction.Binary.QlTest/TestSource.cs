using System.Text;
using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.CSharp;
using Microsoft.CodeAnalysis.Text;
using Semmle.Extraction.CSharp.IL.Trap;

namespace Semmle.Extraction.Binary.QlTest;

/// <summary>Only files discovered by the test driver may be read, never paths supplied by a PDB.</summary>
internal sealed class TestSource(string path, byte[] bytes)
{
    public string PathName { get; } = path;
    public SourceText Text { get; } = SourceText.From(bytes, bytes.Length, Encoding.UTF8);

    public static string Normalize(string file) => Path.GetFullPath(file).Replace('\\', '/');

    public static IReadOnlyDictionary<string, TestSource> ReadSources(
        IReadOnlyList<SourceFile> sources, string trapDir)
    {
        var documents = new Dictionary<string, TestSource>(
            OperatingSystem.IsWindows() ? StringComparer.OrdinalIgnoreCase : StringComparer.Ordinal);
        using var trap = new TrapWriter(Path.Combine(trapDir, "test-comments.trap"));
        var locations = new SourceLocations(trap);
        foreach (var file in sources.Where(s => s.Extractor == ExtractorKind.Cil))
        {
            var path = Normalize(file.RelativePath);
            var source = new TestSource(path, File.ReadAllBytes(path));
            documents.Add(path, source);
            source.ExtractComments(trap, locations);
        }
        return documents;
    }

    private void ExtractComments(TrapWriter trap, SourceLocations locations)
    {
        var tree = CSharpSyntaxTree.ParseText(Text, path: PathName);
        foreach (var trivia in tree.GetRoot().DescendantTrivia())
        {
            if (trivia.Kind() is SyntaxKind.LineDirectiveTrivia or SyntaxKind.LineSpanDirectiveTrivia)
                throw new QlTestException($"Source remapping with #line is unsupported in '{PathName}'.");
            if (!trivia.IsKind(SyntaxKind.SingleLineCommentTrivia))
                continue;

            var span = tree.GetLineSpan(trivia.Span);
            var start = span.StartLinePosition;
            var end = span.EndLinePosition;
            var location = locations.Get(this, start.Line + 1, start.Character + 1,
                end.Line + 1, end.Character + 1);
            trap.WriteTuple("test_comment", trap.DefineFreshLabel(), trivia.ToString()[2..], location);
        }
    }
}

/// <summary>Source files have shared keys, but all labels in these caches belong to one writer.</summary>
internal sealed class SourceLocations(TrapWriter trap)
{
    private readonly Dictionary<TestSource, Label> files = new();
    private readonly Dictionary<(Label, int, int, int, int), Label> spans = new();

    public Label Get(TestSource source, int sl, int sc, int el, int exclusiveEndColumn)
    {
        if (!files.TryGetValue(source, out var file))
        {
            file = trap.DefineLabel($"{source.PathName};sourcefile");
            trap.WriteTuple("files", file, source.PathName);
            files.Add(source, file);
        }

        // Both inputs use exclusive ends. A span ending at the next line's first
        // column ends on the preceding line in CodeQL's inclusive coordinates.
        var ec = exclusiveEndColumn - 1;
        if (ec == 0 && el > sl)
        {
            el--;
            ec = Math.Max(1, source.Text.Lines[el - 1].Span.Length);
        }
        var key = (file, sl, sc, el, ec);
        if (!spans.TryGetValue(key, out var location))
        {
            location = trap.DefineFreshLabel();
            trap.WriteTuple("locations_default", location, file, sl, sc, el, ec);
            spans.Add(key, location);
        }
        return location;
    }
}
