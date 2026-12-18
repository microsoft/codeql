static class Example
{
    static string Source() => "value";
    static void Sink(string value) { }

    public static void Run()
    {
        var value = Source(); // $ call=Source
        Sink(value); // $ call=Sink
    }

    public static void Main() { }

    public static void MultiLine()
    {
        Sink(
            Source()
        ); // $ call=Source call=Sink
    }

    public static void Literals()
    {
#if NET8_0
        // This branch is disabled when parsing without the project's preprocessor symbols.
        _ = "// $ call=NotACall";
#endif
        /* // $ call=NotACall */
        Sink("""
            // $ call=NotACall
            """); // $ call=Sink
        Sink("https://example.com/😀"); // $ call=Sink
    }
}
