namespace Semmle.Extraction.Java.ByteCode.Trap;

/// <summary>
/// A label referencing an entity in a TRAP file, of the form `#123`. Labels are local to the TRAP
/// file that defines them (see <see cref="TrapWriter.DefineFreshLabel"/> and
/// <see cref="TrapWriter.DefineLabel"/>), and the TRAP importer maps each of them to a database ID.
/// This mirrors `Label` in the C# extractor.
/// </summary>
public readonly record struct Label(int Value) {
  public override string ToString() => $"#{Value}";
}
