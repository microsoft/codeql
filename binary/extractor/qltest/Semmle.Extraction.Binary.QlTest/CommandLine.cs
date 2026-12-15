using System.Text;

namespace Semmle.Extraction.Binary.QlTest;

internal static class CommandLine
{
    /// <summary>
    /// Splits a `binary-test-compile` command line into arguments at whitespace. Double quotes
    /// group text containing whitespace and are removed. Backslashes have no special meaning, so
    /// Windows paths can be written as is. No shell is involved, so wildcards are not expanded.
    /// </summary>
    public static List<string> Split(string commandLine)
    {
        var tokens = new List<string>();
        var current = new StringBuilder();
        var inQuotes = false;
        var hasToken = false;
        foreach (var c in commandLine)
        {
            if (c == '"')
            {
                inQuotes = !inQuotes;
                hasToken = true;
            }
            else if (char.IsWhiteSpace(c) && !inQuotes)
            {
                if (hasToken)
                {
                    tokens.Add(current.ToString());
                    current.Clear();
                    hasToken = false;
                }
            }
            else
            {
                current.Append(c);
                hasToken = true;
            }
        }

        if (inQuotes)
        {
            throw new QlTestException($"Unterminated quote in compile command: {commandLine}");
        }
        if (hasToken)
        {
            tokens.Add(current.ToString());
        }
        return tokens;
    }
}
