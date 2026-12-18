static class Example
{
    static void Sink(string value) { }

    public static void Run(string value)
    {
        Sink(value);
    }
}
