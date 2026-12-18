using System.Reflection.PortableExecutable;
using Mono.Cecil;
using Semmle.Extraction.CSharp.IL;
using Semmle.Extraction.CSharp.IL.Trap;

namespace Semmle.Extraction.Binary.QlTest;

internal static class CilExtraction
{
    public static void Extract(IReadOnlyList<string> binaries, IReadOnlyList<SourceFile> sources,
        ExtractorEnvironment env)
    {
        TestSource.ReadSources(sources, env.TrapDir);
        var extractedFixture = false;
        for (var i = 0; i < binaries.Count; i++)
        {
            var path = binaries[i];
            try
            {
                // Windows executable projects also produce a native apphost beside the managed DLL.
                using var image = new PEReader(File.OpenRead(path));
                if (!image.HasMetadata)
                    continue;

                using var trap = new TrapWriter(Path.Combine(env.TrapDir, $"cil-{i}.trap"));
                using (var assembly = AssemblyDefinition.ReadAssembly(path))
                {
                    new ILExtractor(trap).Extract(path, assembly);
                }
                ILExtractor.Archive(path, env.SourceArchiveDir);
                extractedFixture = true;
            }
            catch (Exception e) when (e is IOException or BadImageFormatException)
            {
                throw new QlTestException($"Cannot extract '{path}': {e.Message}");
            }
        }
        if (!extractedFixture)
            throw new QlTestException("No managed CIL test assembly was found in out/.");
    }
}
