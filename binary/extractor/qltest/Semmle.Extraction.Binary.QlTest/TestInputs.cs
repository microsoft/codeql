namespace Semmle.Extraction.Binary.QlTest;

internal enum ExtractorKind
{
    X86,
    Cil,
    Jvm,
}

internal static class ExtractorKinds
{
    public const string Names = "x86, cil, jvm";

    public static ExtractorKind? Parse(string name) => name switch
    {
        "x86" => ExtractorKind.X86,
        "cil" => ExtractorKind.Cil,
        "jvm" => ExtractorKind.Jvm,
        _ => null,
    };

    public static string Name(ExtractorKind kind) => kind switch
    {
        ExtractorKind.X86 => "x86",
        ExtractorKind.Cil => "cil",
        ExtractorKind.Jvm => "jvm",
        _ => throw new ArgumentOutOfRangeException(nameof(kind)),
    };

    /// <summary>The file extensions (in `out/`) that the given extractor accepts.</summary>
    public static IReadOnlyList<string> BinaryExtensions(ExtractorKind kind) => kind switch
    {
        ExtractorKind.X86 or ExtractorKind.Cil => [".exe", ".dll"],
        ExtractorKind.Jvm => [".class", ".jar"],
        _ => throw new ArgumentOutOfRangeException(nameof(kind)),
    };

    /// <summary>
    /// Uses the extractor from the options file if there is one, and otherwise infers it from the
    /// source file extensions.
    /// </summary>
    public static ExtractorKind Determine(TestOptions options, IReadOnlyList<SourceFile> sources)
    {
        if (options.Extractor is { } explicitKind)
        {
            return explicitKind;
        }

        var kinds = sources.Select(s => s.Extractor).Distinct().ToList();
        return kinds.Count switch
        {
            1 => kinds[0],
            0 => throw new QlTestException(
                "Found no source files (.c, .cpp, .cs or .java) to infer the extractor from. " +
                $"Add 'binary-test-extractor: <{Names}>' to the options file."),
            _ => throw new QlTestException(
                $"Found source files for more than one extractor ({string.Join(", ", kinds.Select(Name))}). " +
                "A test directory must contain sources for a single extractor."),
        };
    }
}

/// <summary>A source file in a test directory.</summary>
/// <param name="RelativePath">The path relative to the test directory.</param>
internal sealed record SourceFile(string RelativePath, ExtractorKind Extractor);

internal static class SourceFiles
{
    private static readonly Dictionary<string, ExtractorKind> extractorByExtension =
        new(StringComparer.OrdinalIgnoreCase)
        {
            [".c"] = ExtractorKind.X86,
            [".cpp"] = ExtractorKind.X86,
            [".cs"] = ExtractorKind.Cil,
            [".java"] = ExtractorKind.Jvm,
        };

    /// <summary>
    /// Finds the source files in the test directory and its subdirectories (e.g. Java package
    /// directories), ignoring test databases and project build outputs, including generated
    /// `.cs` files in nested projects' `obj` directories. The result is sorted
    /// so that the source archive is the same on every machine.
    /// </summary>
    public static IReadOnlyList<SourceFile> Find(string testDir)
    {
        var result = new List<SourceFile>();
        Collect(testDir, testDir, result);
        result.Sort((a, b) => StringComparer.Ordinal.Compare(
            a.RelativePath.Replace('\\', '/'), b.RelativePath.Replace('\\', '/')));
        return result;
    }

    private static readonly HashSet<string> buildOutputDirectories = ["out", "bin", "obj"];

    private static void Collect(string testDir, string dir, List<SourceFile> result)
    {
        foreach (var file in Directory.EnumerateFiles(dir))
        {
            if (extractorByExtension.TryGetValue(Path.GetExtension(file), out var kind))
            {
                result.Add(new SourceFile(Path.GetRelativePath(testDir, file), kind));
            }
        }

        foreach (var subDir in Directory.EnumerateDirectories(dir))
        {
            var name = Path.GetFileName(subDir);
            var isBuildOutput = buildOutputDirectories.Contains(name) &&
                (dir == testDir || Directory.EnumerateFiles(dir, "*.csproj").Any());
            if (isBuildOutput || name.EndsWith(".testproj", StringComparison.Ordinal))
            {
                continue;
            }
            Collect(testDir, subDir, result);
        }
    }
}
