/**
 * @name Unsafe Json.NET DuplicatePropertyNameHandling
 * @description Parsing untrusted JSON with Json.NET LINQ-to-JSON without setting
 *              DuplicatePropertyNameHandling to Error silently accepts duplicate properties,
 *              which can let an attacker bypass validation performed by another JSON parser.
 * @kind path-problem
 * @problem.severity error
 * @security-severity 6.5
 * @precision medium
 * @id powershell/microsoft/public/unsafe-duplicate-property-name-handling
 * @tags security
 *       external/cwe/cwe-502
 *       external/cwe/cwe-436
 */

import powershell
import semmle.code.powershell.dataflow.TaintTracking
import semmle.code.powershell.dataflow.flowsources.FlowSources
import JsonNet

/** A call to `JToken`, `JObject` or `JArray` `Parse` or `Load`. */
class JTokenParsingCall extends InvokeMemberExpr {
  JTokenParsingCall() {
    this.isStatic() and
    this.getLowerCaseName() = ["parse", "load"] and
    typeNameMatches(this.getQualifier().(TypeNameExpr).getPossiblyQualifiedName().toLowerCase(),
      ["newtonsoft.json.linq.jtoken", "newtonsoft.json.linq.jobject", "newtonsoft.json.linq.jarray"])
  }

  /**
   * Holds if the `JsonLoadSettings` passed to this call set `DuplicatePropertyNameHandling`
   * to `Error`.
   */
  predicate hasSafeLoadSettings() {
    exists(JsonNetObjectCreation settings, DataFlow::Node arg, Expr value |
      settings.isOfType("newtonsoft.json.linq.jsonloadsettings") and
      arg.asExpr().getExpr() = this.getArgument(1) and
      DataFlow::localFlow(settings, arg) and
      value = settings.getAPropertyValue("duplicatepropertynamehandling")
    |
      getEnumMemberName(value, "newtonsoft.json.linq.duplicatepropertynamehandling") = "error"
      or
      getIntValue(value) = 2
    )
  }
}

module UnsafeDuplicatePropertyNameHandlingConfig implements DataFlow::ConfigSig {
  predicate isSource(DataFlow::Node source) { source instanceof SourceNode }

  predicate isSink(DataFlow::Node sink) {
    exists(JTokenParsingCall call |
      sink.asExpr().getExpr() = call.getArgument(0) and
      not call.hasSafeLoadSettings()
    )
  }

  predicate isAdditionalFlowStep(DataFlow::Node nodeFrom, DataFlow::Node nodeTo) {
    // Readers wrapping untrusted text, such as `[JsonTextReader]::new([StringReader]::new($json))`
    exists(DataFlow::ObjectCreationNode oc |
      nodeFrom = oc.getAnArgument() and
      nodeTo = oc
    )
  }
}

module UnsafeDuplicatePropertyNameHandlingFlow =
  TaintTracking::Global<UnsafeDuplicatePropertyNameHandlingConfig>;

import UnsafeDuplicatePropertyNameHandlingFlow::PathGraph

from
  UnsafeDuplicatePropertyNameHandlingFlow::PathNode source,
  UnsafeDuplicatePropertyNameHandlingFlow::PathNode sink, SourceNode sourceNode
where
  UnsafeDuplicatePropertyNameHandlingFlow::flowPath(source, sink) and
  sourceNode = source.getNode()
select sink.getNode(), source, sink,
  "This JSON is parsed without setting DuplicatePropertyNameHandling to Error, and depends on a $@.",
  sourceNode, sourceNode.getSourceType()
