private import binary as B
private import codeql.util.test.InlineExpectationsTest

module Impl implements InlineExpectationsTestSig {
  class Location = B::Location;

  /** A comment in a test source file, extracted by the binary test driver. */
  class ExpectationComment extends @test_comment {
    /** Gets the comment text without the leading `//`. */
    string getContents() { test_comment(this, result, _) }

    /** Gets the location of this comment. */
    Location getLocation() { test_comment(this, _, result.getRawLocation()) }

    string toString() { result = "//" + this.getContents() }
  }

  string getRelativeUrl(Location location) {
    exists(int sl, int sc, int el, int ec |
      location.hasLocationInfo(_, sl, sc, el, ec) and
      result = location.getFile().getRelativePath() + ":" + sl + ":" + sc + ":" + el + ":" + ec
    )
  }
}
