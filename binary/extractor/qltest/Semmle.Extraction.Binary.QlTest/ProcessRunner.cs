using System.Diagnostics;

namespace Semmle.Extraction.Binary.QlTest;

/// <summary>Runs compilers and extractors with the test directory as working directory.</summary>
internal sealed class ProcessRunner(string workingDirectory)
{
    public void RunCompileCommand(IReadOnlyList<string> args, string optionsFile)
    {
        var program = FindExecutable(args[0])
            ?? throw new QlTestException(
                $"Could not find '{args[0]}' (used by {optionsFile}). Make sure it is installed and on PATH.");

        var exitCode = Run(program, args.Skip(1).ToList(), extraEnvironment: null);
        if (exitCode != 0)
        {
            throw new QlTestException(
                $"Compile command from {optionsFile} failed with exit code {exitCode}: {Format(args)}");
        }
    }

    /// <summary>Runs a program, forwarding its output, and returns its exit code.</summary>
    public int Run(string program, IReadOnlyList<string> args, IDictionary<string, string>? extraEnvironment)
    {
        Console.WriteLine($"qltest: running: {Format([program, .. args])}");
        var startInfo = CreateStartInfo(program, args);
        if (extraEnvironment is not null)
        {
            foreach (var (key, value) in extraEnvironment)
            {
                startInfo.Environment[key] = value;
            }
        }

        using var process = Process.Start(startInfo)
            ?? throw new QlTestException($"Could not start '{program}'.");
        process.WaitForExit();
        return process.ExitCode;
    }

    /// <summary>
    /// Finds a program on PATH. On Windows, `PATHEXT` extensions are tried for names without an
    /// extension.
    /// </summary>
    private string? FindExecutable(string name)
    {
        if (name.Contains('/') || name.Contains('\\'))
        {
            var path = Path.GetFullPath(name, workingDirectory);
            return File.Exists(path) ? path : null;
        }

        var extensions = OperatingSystem.IsWindows() && !Path.HasExtension(name)
            ? (Environment.GetEnvironmentVariable("PATHEXT") ?? ".COM;.EXE;.BAT;.CMD").Split(';', StringSplitOptions.RemoveEmptyEntries)
            : [""];
        var directories = (Environment.GetEnvironmentVariable("PATH") ?? "").Split(Path.PathSeparator, StringSplitOptions.RemoveEmptyEntries);
        foreach (var directory in directories)
        {
            foreach (var extension in extensions)
            {
                var candidate = Path.Combine(directory.Trim('"'), name + extension);
                if (File.Exists(candidate))
                {
                    return candidate;
                }
            }
        }
        return null;
    }

    private ProcessStartInfo CreateStartInfo(string program, IReadOnlyList<string> args)
    {
        var startInfo = new ProcessStartInfo(program)
        {
            UseShellExecute = false,
            WorkingDirectory = workingDirectory,
        };
        foreach (var arg in args)
        {
            startInfo.ArgumentList.Add(arg);
        }
        return startInfo;
    }

    private static string Format(IEnumerable<string> args) =>
        string.Join(" ", args.Select(a => a.Length == 0 || a.Any(char.IsWhiteSpace) ? $"\"{a}\"" : a));
}
