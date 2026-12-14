namespace Semmle.Extraction.Binary.QlTest;

/// <summary>The contents of a test directory's `options` file.</summary>
internal sealed class TestOptions
{
    private const string CompileKey = "binary-test-compile";
    private const string ExtractorKey = "binary-test-extractor";
    private const string ReadmeHint = "See binary/ql/test/README.md for example options files.";

    public string FilePath { get; }

    /// <summary>The compile command lines, in the order they should run.</summary>
    public IReadOnlyList<string> CompileCommands { get; }

    /// <summary>The extractor explicitly requested by the options file, if any.</summary>
    public ExtractorKind? Extractor { get; }

    private TestOptions(string filePath, IReadOnlyList<string> compileCommands, ExtractorKind? extractor)
    {
        FilePath = filePath;
        CompileCommands = compileCommands;
        Extractor = extractor;
    }

    /// <summary>
    /// Reads `options` from the test directory itself. Options files are deliberately not
    /// inherited from parent directories, so that each test is self-contained.
    /// </summary>
    public static TestOptions Load(string testDir)
    {
        var path = Path.Combine(testDir, "options");
        if (!File.Exists(path))
        {
            throw new QlTestException(
                $"No 'options' file in {testDir}. Each test directory needs one with at least one " +
                $"'{CompileKey}: <command line>' entry. {ReadmeHint}");
        }

        var commands = new List<string>();
        ExtractorKind? extractor = null;
        var lineNumber = 0;
        foreach (var rawLine in File.ReadAllLines(path))
        {
            lineNumber++;
            var line = rawLine.Trim();
            if (line.Length == 0 || line.StartsWith('#'))
            {
                continue;
            }

            var colon = line.IndexOf(':');
            if (colon < 0)
            {
                throw new QlTestException($"{path}:{lineNumber}: expected 'key: value', but found '{line}'.");
            }
            var key = line[..colon].Trim();
            var value = line[(colon + 1)..].Trim();

            switch (key)
            {
                case CompileKey:
                    if (value.Length == 0)
                    {
                        throw new QlTestException($"{path}:{lineNumber}: '{CompileKey}' needs a command line.");
                    }
                    commands.Add(value);
                    break;
                case ExtractorKey:
                    if (extractor is not null)
                    {
                        throw new QlTestException($"{path}:{lineNumber}: '{ExtractorKey}' is specified more than once.");
                    }
                    extractor = ExtractorKinds.Parse(value)
                        ?? throw new QlTestException(
                            $"{path}:{lineNumber}: unknown extractor '{value}'. Expected one of: {ExtractorKinds.Names}.");
                    break;
                default:
                    throw new QlTestException(
                        $"{path}:{lineNumber}: unknown key '{key}'. Expected '{CompileKey}' or '{ExtractorKey}'.");
            }
        }

        if (commands.Count == 0)
        {
            throw new QlTestException($"{path} has no '{CompileKey}' entry. {ReadmeHint}");
        }

        return new TestOptions(path, commands, extractor);
    }
}
