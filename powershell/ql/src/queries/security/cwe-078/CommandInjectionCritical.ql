/**
 * @name External input used as PowerShell code
 * @description Using externally controlled text as PowerShell code may allow an attacker
 *              to change what code is interpreted.
 * @kind path-problem
 * @problem.severity error
 * @security-severity 9.8
 * @precision high
 * @id powershell/microsoft/public/command-injection-critical
 * @tags correctness
 *       security
 *       external/cwe/cwe-078
 */

import PowerShellCodeTextSinks
import semmle.code.powershell.dataflow.DataFlow
import semmle.code.powershell.dataflow.TaintTracking
import semmle.code.powershell.dataflow.flowsources.FlowSources

private module Config implements DataFlow::ConfigSig {
  predicate isSource(DataFlow::Node source) {
    source instanceof SourceNode and not source instanceof EnvironmentVariableSource
  }

  predicate isSink(DataFlow::Node sink) { sink = getAPowerShellCodeTextSink() }

  predicate isBarrier(DataFlow::Node node) {
    // Scalar integer binding cannot carry arbitrary PowerShell syntax.
    node.asParameter().getStaticType() = ["int32", "int64"]
  }
}

module CommandInjectionCriticalFlow = TaintTracking::Global<Config>;

import CommandInjectionCriticalFlow::PathGraph

from CommandInjectionCriticalFlow::PathNode source, CommandInjectionCriticalFlow::PathNode sink
where CommandInjectionCriticalFlow::flowPath(source, sink)
select sink.getNode(), source, sink, "This PowerShell code depends on $@.", source.getNode(),
  "external input"
