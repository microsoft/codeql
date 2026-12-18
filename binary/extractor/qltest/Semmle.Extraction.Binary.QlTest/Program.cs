namespace Semmle.Extraction.Binary.QlTest;

/// <summary>
/// The `qltest` hook for the binary extractor. `codeql test run` invokes it (via
/// `tools/qltest.{sh,cmd}`) with a test directory as the working directory. It compiles the
/// test's sources using the commands in the test's `options` file, and then extracts the
/// resulting binaries with the x86, CIL or JVM extractor. See `binary/ql/test/README.md`.
/// </summary>
internal static class Program
{
    private static int Main()
    {
        try
        {
            return Run(Directory.GetCurrentDirectory());
        }
        catch (QlTestException e)
        {
            Console.Error.WriteLine($"qltest: error: {e.Message}");
            return 1;
        }
    }

    private static int Run(string testDir)
    {
        var env = ExtractorEnvironment.FromProcessEnvironment();
        var options = TestOptions.Load(testDir);
        var sources = SourceFiles.Find(testDir);
        var extractor = ExtractorKinds.Determine(options, sources);

        var outDir = Path.Combine(testDir, "out");
        if (Directory.Exists(outDir))
        {
            Directory.Delete(outDir, recursive: true);
        }
        Directory.CreateDirectory(outDir);

        var runner = new ProcessRunner(testDir);
        foreach (var command in options.CompileCommands)
        {
            List<string> args;
            try
            {
                args = CommandLine.Split(command);
                if (args.Count == 0 || args[0].Length == 0)
                {
                    throw new QlTestException("empty compile command.");
                }
            }
            catch (QlTestException e)
            {
                throw new QlTestException($"{options.FilePath}: {e.Message}");
            }
            runner.RunCompileCommand(args, options.FilePath);
        }

        SourceArchive.Add(testDir, sources, env.SourceArchiveDir);

        return Extraction.Extract(extractor, outDir, env, runner, sources);
    }
}

/// <summary>An error that should be reported to the user, after which the test fails.</summary>
internal sealed class QlTestException(string message) : Exception(message);
