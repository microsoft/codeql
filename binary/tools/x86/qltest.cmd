@echo off

rem Compiles the test's sources and extracts the result. See binary/ql/test/README.md.
type NUL && "%CODEQL_EXTRACTOR_BINARY_ROOT%\tools\%CODEQL_PLATFORM%\Semmle.Extraction.Binary.QlTest.exe"

exit /b %ERRORLEVEL%
