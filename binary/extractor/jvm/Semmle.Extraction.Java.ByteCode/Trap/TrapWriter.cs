using System.IO;
using System.Text;

namespace Semmle.Extraction.Java.ByteCode.Trap;

/// <summary>
/// Simple TRAP file writer - writes tuples as text lines.
/// Reused pattern from CIL extractor.
/// </summary>
public class TrapWriter : IDisposable {
  private readonly TextWriter writer;
  private readonly string trapFilePath;
  private int nextLabel = 1;

  public TrapWriter(string outputPath) {
    trapFilePath = outputPath;
    // Ensure directory exists
    var dir = Path.GetDirectoryName(trapFilePath);
    if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir)) {
      Directory.CreateDirectory(dir);
    }
    writer = new StreamWriter(trapFilePath);
  }

  /// <summary>
  /// Defines a label for a new entity (`#n=*`), which is distinct from all other entities.
  /// Like in the C# extractor, entities are referred to by labels rather than by raw integer
  /// IDs: the TRAP importer would take raw integers as global database IDs, which would collide
  /// with the IDs of entities from other TRAP files.
  /// </summary>
  public Label DefineFreshLabel() {
    var label = new Label(nextLabel++);
    writer.WriteLine($"{label}=*");
    return label;
  }

  /// <summary>
  /// Defines a label for the entity with the given key (`#n=@"key"`). All labels that are
  /// defined with the same key, in any TRAP file, refer to the same entity.
  /// </summary>
  public Label DefineLabel(string key) {
    var label = new Label(nextLabel++);
    writer.Write($"{label}=@\"");
    writer.Write(EscapeKey(key));
    writer.WriteLine('"');
    return label;
  }

  /// <summary>
  /// Escapes the characters that have a special meaning in TRAP keys, in the same way as the
  /// C# extractor's `EscapingTextWriter`.
  /// </summary>
  private static string EscapeKey(string key) {
    var sb = new StringBuilder(key.Length);
    foreach (var c in key) {
      sb.Append(c switch {
        '&' => "&amp;",
        '{' => "&lbrace;",
        '}' => "&rbrace;",
        '"' => "&quot;",
        '@' => "&commat;",
        '#' => "&num;",
        _ => c.ToString(),
      });
    }
    return sb.ToString();
  }

  /// <summary>
  /// Write a tuple to the TRAP file.
  /// Format: predicate(arg1, arg2, ...)
  /// </summary>
  public void WriteTuple(string predicate, params object[] args) {
    writer.Write(predicate);
    writer.Write('(');

    for (int i = 0; i < args.Length; i++) {
      if (i > 0)
        writer.Write(", ");

      WriteValue(args[i]);
    }

    writer.WriteLine(')');
  }

  private void WriteValue(object value) {
    switch (value) {
      case Label label:
        writer.Write(label);
        break;
      case int i:
        writer.Write(i);
        break;
      case long l:
        writer.Write(l);
        break;
      case float f:
        WriteFloat(f);
        break;
      case double d:
        WriteDouble(d);
        break;
      case string s:
        // Escape string and wrap in quotes
        writer.Write('"');
        writer.Write(EscapeString(s));
        writer.Write('"');
        break;
      case null:
        writer.Write("null");
        break;
      default:
        writer.Write(value.ToString());
        break;
    }
  }

  private void WriteFloat(float f) {
    // Use InvariantCulture to ensure decimal point is '.' not ','
    var str = f.ToString("G", System.Globalization.CultureInfo.InvariantCulture);
    writer.Write(str);
    // Ensure there's always a decimal point so CodeQL parses it as a float
    if (!str.Contains('.') && !str.Contains('E') && !str.Contains('e'))
      writer.Write(".0");
  }

  private void WriteDouble(double d) {
    // Use InvariantCulture to ensure decimal point is '.' not ','
    var str = d.ToString("G", System.Globalization.CultureInfo.InvariantCulture);
    writer.Write(str);
    // Ensure there's always a decimal point so CodeQL parses it as a float
    if (!str.Contains('.') && !str.Contains('E') && !str.Contains('e'))
      writer.Write(".0");
  }

  /// <summary>
  /// Escapes a string for a TRAP string literal, like the C# extractor does: the only escape
  /// sequence is a doubled quote. (Backslashes have no special meaning in TRAP.)
  /// </summary>
  private static string EscapeString(string s) => Truncate(s).Replace("\"", "\"\"");

  /// <summary>
  /// The maximum number of UTF-8 bytes of a string in a TRAP file, like in the C# extractor.
  /// </summary>
  private const int MaxStringBytes = 1 << 20;

  /// <summary>
  /// Truncates a string so that its UTF-8 encoding does not exceed `MaxStringBytes` bytes, without
  /// splitting a surrogate pair.
  /// </summary>
  private static string Truncate(string s) {
    if (Encoding.UTF8.GetMaxByteCount(s.Length) <= MaxStringBytes ||
        Encoding.UTF8.GetByteCount(s) <= MaxStringBytes) {
      return s;
    }

    var bytes = 0;
    var length = 0;
    while (length < s.Length) {
      var charCount = char.IsSurrogatePair(s, length) ? 2 : 1;
      var byteCount = Encoding.UTF8.GetByteCount(s.AsSpan(length, charCount));
      if (bytes + byteCount > MaxStringBytes) {
        break;
      }
      bytes += byteCount;
      length += charCount;
    }
    return s[..length];
  }

  public void Dispose() {
    writer.Dispose();
  }
}
