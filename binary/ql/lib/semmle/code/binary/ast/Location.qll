import File

private newtype TLocation =
  MkLocation(@location loc) or
  MkEmptyLocation() // This makes sure any database (not just databases created with `codeql test run`) has at least one location entry.

/**
 * A location of a program element.
 */
class Location extends TLocation {
  /** Gets the extracted location, if any. */
  @location getRawLocation() { this = MkLocation(result) }

  /** Gets the file of the location. */
  File getFile() { locations_default(this.getRawLocation(), result, _, _, _, _) }

  /**
   * Holds if this element is at the specified location.
   * The location spans column `startcolumn` of line `startline` to
   * column `endcolumn` of line `endline` in file `filepath`.
   * For more information, see
   * [Locations](https://codeql.github.com/docs/writing-codeql-queries/providing-locations-in-codeql-queries/).
   */
  predicate hasLocationInfo(
    string filepath, int startline, int startcolumn, int endline, int endcolumn
  ) {
    exists(File f |
      locations_default(this.getRawLocation(), f, startline, startcolumn, endline, endcolumn) and
      filepath = f.getAbsolutePath()
    )
  }

  /** Gets a textual representation of this location. */
  string toString() {
    exists(string path, int sl, int sc, int el, int ec |
      this.hasLocationInfo(path, sl, sc, el, ec)
    |
      toUrl(path, sl, sc, el, ec, result)
    )
  }

  /** Gets the 1-based line number (inclusive) where this location starts. */
  int getStartLine() { this.hasLocationInfo(_, result, _, _, _) }

  /** Gets the 1-based line number (inclusive) where this location ends. */
  int getEndLine() { this.hasLocationInfo(_, _, _, result, _) }

  /** Gets the 1-based column number (inclusive) where this location starts. */
  int getStartColumn() { this.hasLocationInfo(_, _, result, _, _) }

  /** Gets the 1-based column number (inclusive) where this location ends. */
  int getEndColumn() { this.hasLocationInfo(_, _, _, _, result) }

  /** Holds if this location starts strictly before the specified location. */
  pragma[inline]
  predicate strictlyBefore(Location other) {
    this.getStartLine() < other.getStartLine()
    or
    this.getStartLine() = other.getStartLine() and this.getStartColumn() < other.getStartColumn()
  }
}

/** An empty location. */
class EmptyLocation extends Location, MkEmptyLocation {
  override predicate hasLocationInfo(
    string filepath, int startline, int startcolumn, int endline, int endcolumn
  ) {
    filepath = "" and
    startline = 0 and
    startcolumn = 0 and
    endline = 0 and
    endcolumn = 0
  }
}
