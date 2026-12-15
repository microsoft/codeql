#!/bin/bash

# Compiles the test's sources and extracts the result. See binary/ql/test/README.md.

set -eu

exec "$CODEQL_EXTRACTOR_BINARY_ROOT/tools/$CODEQL_PLATFORM/Semmle.Extraction.Binary.QlTest"
