import java
import semmle.code.java.security.PathSanitizer
import utils.test.InlineFlowTest

module ContainmentConfig implements DataFlow::ConfigSig {
  predicate isSource(DataFlow::Node source) { DefaultFlowConfig::isSource(source) }

  predicate isSink(DataFlow::Node sink) { DefaultFlowConfig::isSink(sink) }

  predicate isBarrier(DataFlow::Node node) { node instanceof PathInjectionSanitizer }
}

import TaintFlowTest<ContainmentConfig>
