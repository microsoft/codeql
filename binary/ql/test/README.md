# Binary tests

Tests for the binary analysis libraries, covering three extractors that share one
database schema:

- **x86**: native x86-64 PE binaries compiled from C/C++;
- **CIL**: .NET assemblies compiled from C#;
- **JVM**: Java bytecode compiled from Java.

Test directories contain **source files only**. When `codeql test run` extracts a test directory, the
binary extractor's test driver (`binary/extractor/qltest`):

1. reads the test directory's `options` file;
2. deletes `out/` and runs the `binary-test-compile` commands, which compile the sources into `out/`;
3. copies the sources into the test database's source archive;
4. extracts the binaries in `out/` with the x86, CIL or JVM extractor.

The compiled binaries are left in `out/` so you can inspect them, e.g. with `javap -c -p`,
ILSpy/`ildasm` or `dumpbin /disasm`. `out/` and `*.testproj` are git-ignored: never commit them.

## Layout

```
library-tests/
  x86/<topic>/   main.c                 options  Foo.ql  Foo.expected
  cil/<topic>/   Test.cs  test.csproj   options  Foo.ql  Foo.expected
  jvm/<topic>/   Test.java              options  Foo.ql  Foo.expected
```

A test directory contains sources for exactly one extractor.

## Running the tests

1. Build the `binary` extractor pack, which is the extractor of this test pack, into your CodeQL CLI
   folder, together with the extractors for the tests you want to run:
   - `-qltest`: the test driver, shared CIL extraction library and pack metadata (always needed)
   - `-x86`: the x86 extractor (Windows only; run it with `-init` first, which fetches its
     dependencies)
   - `-cil`: the standalone CIL extractor (not required for CIL tests)
   - `-jvm`: the JVM extractor

   Use `binary/build-macos.sh` on macOS and Linux, and `binary/build-win64.ps1` on Windows, each
   option with `-cliFolder <cli>`. The driver runs CIL extraction in-process and invokes the x86
   and JVM executables in the `binary` pack's `tools/<platform>` folder. Build the tools with
   the same .NET SDK, as they share one copy of the .NET runtime there.
2. Make sure the compilers used by the `options` files are installed and on `PATH` (see below).
   For x86 tests, this means running from a Visual Studio developer prompt, so that `cl` works.
3. Run `codeql test run binary/ql/test` (or a subdirectory). Use `--learn` to create or update
   `.expected` files.

If the `binary` pack is not in the CLI folder, pass its parent folder with `--search-path`.

On pull requests, the "Run tests for changed queries" workflow
(`.github/workflows/changed-query-tests.yml`) runs the tests affected by a change. When those
include binary tests, its `prepare-binary-tests` action (`.github/actions/prepare-binary-tests`)
builds the `binary` pack with `-qltest -cil -jvm` first. The workflow runs on Linux, so the action
skips x86 tests (those in an `x86` directory), which need Windows.

## The `options` file

Every test directory needs its own `options` file. Options files are not inherited from parent
directories, so each test is self-contained. Each line has the form `key: value`; empty lines and
lines starting with `#` are ignored.

| Key | Meaning |
| --- | --- |
| `binary-test-compile` | Required. A command line that compiles the sources into `out/`. Can be given several times; the commands run in order, in the test directory. |
| `binary-test-extractor` | Optional: `x86`, `cil` or `jvm`. By default, the extractor is inferred from the source files: `.c`/`.cpp` → x86, `.cs` → CIL, `.java` → JVM. |

Commands run in the test directory, without a shell. They are split at whitespace; use double
quotes around arguments that contain whitespace. Backslashes have no special meaning. Wildcards such
as `*.java` are not expanded, so list the source files explicitly, and write the output to `out/`.

The test driver extracts every file in `out/` that the extractor accepts (`.exe`/`.dll` for x86 and
CIL, `.class`/`.jar` for JVM).

Compiler versions are not pinned: the commands use whatever compilers are installed. Results can
therefore differ between compiler versions.

### Example: C → x86-64 PE (MSVC)

```
binary-test-compile: cl /nologo /O1 /Brepro /Foout\ /Feout\test.exe main.c /link /Brepro /INCREMENTAL:NO
```

`/Brepro` replaces timestamps with a hash of the contents. `cl` only works in a Visual Studio
developer environment, so run x86 tests from a "Developer Command Prompt" or "Developer PowerShell"
(or any shell in which `vcvars64.bat` has been run).

### Example: C# → CIL

```
binary-test-compile: dotnet build test.csproj -c Release -o out --nologo
```

together with a project file, e.g. `test.csproj`:

```xml
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net8.0</TargetFramework>
    <DebugType>portable</DebugType>
    <DeterministicSourcePaths>false</DeterministicSourcePaths>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
    <OutputType>Library</OutputType>
  </PropertyGroup>
</Project>
```

The project compiles all `.cs` files in the test directory. `dotnet build` also writes an `obj/`
directory there, which is git-ignored and not treated as test sources. If the installed .NET SDK
doesn't match the target framework, `dotnet build` downloads the reference assemblies from NuGet.

### Inline expectations for CIL

CIL tests must be self-contained. Build every managed assembly in `out/` from the test's own
sources and include its matching portable PDB. Multiple assemblies are supported, but don't copy
third-party DLLs into `out/`. The driver skips native apphosts.

The driver uses the PDBs to map IL instructions to C# source spans and extracts `//` comments
using Roslyn's syntax parser. No `options` switch is needed. Standalone CIL extraction does
neither. Do not remap source paths. Rebuild with `-qltest` after changing the driver or dbscheme.

For library tests, import `utils.test.InlineExpectationsTest`, implement `TestSig` and import
`MakeTest` as in [Calls.ql](library-tests/cil/inline-expectations/Calls.ql). This test checks
the static targets of IR calls against `call` annotations. For example:

```csharp
var value = Source(); // $ call=Source
Sink(value);          // $ call=Sink
```

Put a comment on the **last line** of a multiline
statement. For two targets on one line, use `// $ call=Source call=Sink`. The matcher checks
presence, not multiplicity. A passing library test normally has an empty `.expected` file.
Use table tests for exact IL offsets, instruction counts and code without a visible sequence point.
The driver does not support `#line` remapping or expectations inside conditional compilation blocks.

Run `codeql test run --learn` to generate baselines, check the results, then rerun without
`--learn`. To check an assertion, temporarily remove a marker: the test should report the
corresponding unexpected result.

### Example: Java → JVM bytecode

```
binary-test-compile: javac --release 17 -g:none -d out/classes Test.java
```

To test a `.jar` instead, add a second command, for example:

```
binary-test-compile: jar --create --file out/test.jar -C out/classes .
```

Note that the test driver then extracts both the `.class` files and the `.jar`.
