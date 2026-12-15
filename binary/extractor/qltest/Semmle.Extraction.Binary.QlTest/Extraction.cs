namespace Semmle.Extraction.Binary.QlTest;

/// <summary>The environment that `codeql test run` sets up for the binary extractor.</summary>
internal sealed record ExtractorEnvironment(
    string Root, string Platform, string TrapDir, string SourceArchiveDir, string ScratchDir)
{
    public const string Prefix = "CODEQL_EXTRACTOR_BINARY_";

    public static ExtractorEnvironment FromProcessEnvironment() => new(
        Require(Prefix + "ROOT"),
        Require("CODEQL_PLATFORM"),
        Require(Prefix + "TRAP_DIR"),
        Require(Prefix + "SOURCE_ARCHIVE_DIR"),
        Require(Prefix + "SCRATCH_DIR"));

    private static string Require(string name) =>
        Environment.GetEnvironmentVariable(name) is { Length: > 0 } value
            ? value
            : throw new QlTestException($"{name} is not set. This program is meant to be run by 'codeql test run'.");
}

internal static class SourceArchive
{
    /// <summary>
    /// Copies the sources into the database's source archive, so they can be inspected next to
    /// the extracted binaries. Paths follow the source archive convention of using the absolute
    /// path, with the leading separator removed and `:` replaced by `_`.
    /// </summary>
    public static void Add(string testDir, IReadOnlyList<SourceFile> sources, string archiveDir)
    {
        foreach (var source in sources)
        {
            var absolute = Path.GetFullPath(source.RelativePath, testDir);
            var archived = Path.Combine(archiveDir, absolute.Replace(':', '_').TrimStart('/', '\\'));
            Directory.CreateDirectory(Path.GetDirectoryName(archived)!);
            File.Copy(absolute, archived, overwrite: true);
        }
    }
}

internal static class Extraction
{
    private const string CilExtractor = "Semmle.Extraction.CSharp.IL";
    private const string JvmExtractor = "Semmle.Extraction.Java.ByteCode";

    /// <summary>
    /// Extracts every file in `out/` that the extractor accepts, and returns the extractor's
    /// exit code.
    /// </summary>
    public static int Extract(ExtractorKind kind, string outDir, ExtractorEnvironment env, ProcessRunner runner)
    {
        var extensions = ExtractorKinds.BinaryExtensions(kind);
        var binaries = Directory.EnumerateFiles(outDir, "*", SearchOption.AllDirectories)
            .Where(f => extensions.Contains(Path.GetExtension(f), StringComparer.OrdinalIgnoreCase))
            .Order(StringComparer.Ordinal)
            .ToList();
        if (binaries.Count == 0)
        {
            throw new QlTestException(
                $"The compile commands produced no files in {outDir} that the {ExtractorKinds.Name(kind)} " +
                $"extractor accepts ({string.Join(", ", extensions)}).");
        }

        Directory.CreateDirectory(env.ScratchDir);
        Directory.CreateDirectory(env.TrapDir);
        var fileList = Path.Combine(env.ScratchDir, "qltest-files.txt");
        File.WriteAllLines(fileList, binaries);

        return kind switch
        {
            ExtractorKind.X86 => ExtractX86(runner, env, fileList),
            ExtractorKind.Cil => ExtractCil(runner, env, fileList),
            ExtractorKind.Jvm => ExtractJvm(runner, env, fileList),
            _ => throw new ArgumentOutOfRangeException(nameof(kind)),
        };
    }

    private static int ExtractX86(ProcessRunner runner, ExtractorEnvironment env, string fileList)
    {
        // The x86 extractor currently only builds on Windows.
        var program = InstalledExtractor(env, "extractor", "x86", "build-win64.ps1 -x86");
        return runner.Run(program, ["--file-list", fileList], extraEnvironment: null);
    }

    private static int ExtractCil(ProcessRunner runner, ExtractorEnvironment env, string fileList)
    {
        var program = InstalledExtractor(env, CilExtractor, "CIL", $"{BuildScript} -cil");
        return runner.Run(program, [fileList], EnvironmentFor("CIL"));
    }

    private static int ExtractJvm(ProcessRunner runner, ExtractorEnvironment env, string fileList)
    {
        var program = InstalledExtractor(env, JvmExtractor, "JVM", $"{BuildScript} -jvm");
        return runner.Run(program, [fileList], EnvironmentFor("JVM"));
    }

    /// <summary>
    /// Gets the path of an extractor executable in the binary extractor pack's `tools/<platform>`
    /// directory, where the build scripts install each extractor (see `binary/ql/test/README.md`).
    /// </summary>
    private static string InstalledExtractor(ExtractorEnvironment env, string name, string displayName, string buildCommand)
    {
        var fileName = OperatingSystem.IsWindows() ? name + ".exe" : name;
        var path = Path.Combine(env.Root, "tools", env.Platform, fileName);
        return File.Exists(path)
            ? path
            : throw new QlTestException(
                $"The {displayName} extractor is not installed at {path}. " +
                $"Install it with '{buildCommand} -cliFolder <cli>'.");
    }

    private static string BuildScript => OperatingSystem.IsWindows() ? "build-win64.ps1" : "build-macos.sh";

    /// <summary>
    /// Gets the environment for an extractor that reads `CODEQL_EXTRACTOR_<language>_*` variables:
    /// each of them points at the binary extractor's equivalent, so that the extractor writes into
    /// the test database (all extractors share the same dbscheme). The pack root is not mapped.
    /// </summary>
    private static Dictionary<string, string> EnvironmentFor(string language)
    {
        var languagePrefix = $"CODEQL_EXTRACTOR_{language}_";
        var environment = new Dictionary<string, string>();
        foreach (System.Collections.DictionaryEntry entry in Environment.GetEnvironmentVariables())
        {
            var key = (string)entry.Key;
            if (key.StartsWith(ExtractorEnvironment.Prefix, StringComparison.Ordinal) &&
                key != ExtractorEnvironment.Prefix + "ROOT")
            {
                environment[languagePrefix + key[ExtractorEnvironment.Prefix.Length..]] = (string)entry.Value!;
            }
        }
        return environment;
    }
}
