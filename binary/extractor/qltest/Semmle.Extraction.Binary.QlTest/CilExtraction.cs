using System.Reflection.PortableExecutable;
using Mono.Cecil;
using Mono.Cecil.Cil;
using Semmle.Extraction.CSharp.IL;
using Semmle.Extraction.CSharp.IL.Trap;

namespace Semmle.Extraction.Binary.QlTest;

internal static class CilExtraction
{
    public static void Extract(IReadOnlyList<string> binaries, IReadOnlyList<SourceFile> sources,
        ExtractorEnvironment env)
    {
        var documents = TestSource.ReadSources(sources, env.TrapDir);
        var extractedFixture = false;
        var hasLocations = false;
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
                using (var assembly = AssemblyDefinition.ReadAssembly(path, new ReaderParameters { ReadSymbols = true }))
                {
                    var mapper = new InstructionLocations(trap, documents);
                    new ILExtractor(trap, mapper.OnInstruction).Extract(path, assembly);
                    hasLocations |= mapper.HasLocations;
                }
                ILExtractor.Archive(path, env.SourceArchiveDir);
                extractedFixture = true;
            }
            catch (Exception e) when (e is IOException or BadImageFormatException or
                SymbolsNotFoundException or SymbolsNotMatchingException)
            {
                throw new QlTestException($"Cannot extract '{path}' with its portable PDB: {e.Message}");
            }
        }
        if (!extractedFixture)
            throw new QlTestException("No managed CIL test assembly was found in out/.");
        if (!hasLocations)
            throw new QlTestException("No CIL instructions mapped to test sources. Check PathMap and DeterministicSourcePaths.");
    }

    private sealed class InstructionLocations(TrapWriter trap, IReadOnlyDictionary<string, TestSource> sources)
    {
        private readonly SourceLocations locations = new(trap);
        private MethodDefinition? method;
        private int nextPoint;
        private Label? location;

        public bool HasLocations { get; private set; }

        public void OnInstruction(MethodDefinition current, Instruction instruction, Label instructionId)
        {
            if (method != current)
            {
                method = current;
                nextPoint = 0;
                location = null;
            }

            // A point covers a range of offsets. A hidden point ends the preceding range.
            var points = current.DebugInformation.SequencePoints;
            while (nextPoint < points.Count && points[nextPoint].Offset <= instruction.Offset)
            {
                var point = points[nextPoint++];
                location = null;
                if (!point.IsHidden && sources.TryGetValue(TestSource.Normalize(point.Document.Url), out var source))
                {
                    location = locations.Get(source, point.StartLine, point.StartColumn, point.EndLine, point.EndColumn);
                }
            }
            if (location is { } id)
            {
                trap.WriteTuple("instruction_location", instructionId, id);
                HasLocations = true;
            }
        }
    }
}
