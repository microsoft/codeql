import semmle.code.binary.ast.ir.IR
import utils.test.InlineExpectationsTest

module Calls implements TestSig {
  string getARelevantTag() { result = "call" }

  predicate hasActualResult(Location location, string element, string tag, string value) {
    exists(CallInstruction call |
      location = call.getLocation() and
      element = call.toString() and
      tag = "call" and
      value = call.getStaticTarget().getName()
    )
  }
}

import MakeTest<Calls>
