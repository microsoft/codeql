/**
 * Provides taint tracking configurations for reasoning about path-injection
 * (CWE-022) and remote file write (CWE-073) vulnerabilities.
 *
 * Note, for performance reasons: only import this file if
 * `PathInjectionFlow` or `RemoteFileWriteFlow` is needed, otherwise
 * `PathInjectionCustomizations` should be imported instead.
 */

import powershell
import semmle.code.powershell.dataflow.DataFlow
import semmle.code.powershell.dataflow.TaintTracking
import PathInjectionCustomizations::PathInjection

private module PathInjectionConfig implements DataFlow::ConfigSig {
  predicate isSource(DataFlow::Node source) { source instanceof Source }

  predicate isSink(DataFlow::Node sink) { sink instanceof Sink }

  predicate isBarrier(DataFlow::Node node) { node instanceof Sanitizer }

  predicate isAdditionalFlowStep(DataFlow::Node node1, DataFlow::Node node2) {
    additionalTaintStep(node1, node2)
  }
}

/**
 * Taint-tracking for reasoning about path-injection vulnerabilities.
 */
module PathInjectionFlow = TaintTracking::Global<PathInjectionConfig>;

/** Gets `e` with any surrounding parentheses removed. */
private Expr stripParens(Expr e) {
  result = e and not e instanceof ParenExpr
  or
  result = stripParens(e.(ParenExpr).getExpr())
}

/** Holds if `e` is a constant string, such as `".txt"`. */
private predicate isConstantString(Expr e) { stripParens(e) instanceof StringConstExpr }

/**
 * Holds if the format string `fmt` ends with literal text rather than a
 * format item.
 */
bindingset[fmt]
private predicate formatEndsWithLiteral(string fmt) { not fmt.trim().regexpMatch("(?s).*\\}") }

/**
 * A path that is built from several parts, where the final part (for example,
 * the file name or extension) is a constant. A remote value that is used in
 * such a path does not control the end of the path.
 */
private class ConstantEndOfPathBarrier extends DataFlow::Node {
  ConstantEndOfPathBarrier() {
    exists(Expr e | e = this.asExpr().getExpr() |
      // `[System.IO.Path]::Combine($dir, "file.txt")`
      exists(InvokeMemberExpr ie, int n |
        ie = e and
        ie.isStatic() and
        ie.getQualifier().(TypeNameExpr).getPossiblyQualifiedName().toLowerCase() =
          ["system.io.path", "io.path"] and
        ie.getLowerCaseName() = ["combine", "join"] and
        n = count(ie.getAnArgument()) and
        n > 1 and
        isConstantString(ie.getArgument(n - 1))
      )
      or
      // `Join-Path $dir "file.txt"`
      isConstantString(e.(JoinPath).getChildPath())
      or
      // `$dir + ".txt"`
      isConstantString(e.(AddExpr).getRight())
      or
      // `"$dir.txt"`
      exists(ExpandableStringExpr es, Location esl | es = e and esl = es.getLocation() |
        not exists(Location l | l = es.getAnExpr().getLocation() |
          l.getEndLine() = esl.getEndLine() and
          l.getEndColumn() = esl.getEndColumn() - 1
        )
      )
      or
      // `"{0}.txt" -f $name`
      formatEndsWithLiteral(stripParens(e.(FormatExpr).getLeft()).(StringConstExpr).getValueString())
      or
      // `$name.Insert(0, $prefix)` / `$name.ToString()`
      e.(InvokeMemberExpr).getLowerCaseName() = ["tostring", "insert"]
    )
  }
}

private module RemoteFileWritePathConfig implements DataFlow::ConfigSig {
  predicate isSource(DataFlow::Node source) { source instanceof Source }

  predicate isSink(DataFlow::Node sink) { sink.(Sink).isWrite() }

  predicate isBarrier(DataFlow::Node node) {
    node instanceof Sanitizer or
    node instanceof ConstantEndOfPathBarrier
  }

  predicate isAdditionalFlowStep(DataFlow::Node node1, DataFlow::Node node2) {
    additionalTaintStep(node1, node2)
  }
}

/**
 * Taint-tracking for reasoning about remote control of the path of a file
 * system write operation.
 */
module RemoteFileWriteFlow = TaintTracking::Global<RemoteFileWritePathConfig>;

private module RemoteFileWriteDataConfig implements DataFlow::ConfigSig {
  predicate isSource(DataFlow::Node source) { source instanceof Source }

  predicate isSink(DataFlow::Node sink) { sink = any(Sink s).getADataNode() }

  predicate isAdditionalFlowStep(DataFlow::Node node1, DataFlow::Node node2) {
    additionalTaintStep(node1, node2)
  }

  predicate allowImplicitRead(DataFlow::Node node, DataFlow::ContentSet cs) {
    isSink(node) and cs.isAnyElement()
  }
}

/**
 * Taint-tracking for reasoning about remote control of the content written
 * by a file system write operation.
 */
module RemoteFileWriteDataFlow = TaintTracking::Global<RemoteFileWriteDataConfig>;

/**
 * Holds if the remotely-controlled path `sink`, which originates from `source`,
 * is used in a file system write operation whose written content (if any) is
 * also controlled by a remote source in the same script.
 */
predicate remoteFileWrite(RemoteFileWriteFlow::PathNode source, RemoteFileWriteFlow::PathNode sink) {
  RemoteFileWriteFlow::flowPath(source, sink) and
  exists(Sink s | s = sink.getNode() |
    // The operation creates, overwrites, moves or deletes the file without
    // writing caller-supplied content
    not exists(s.getADataNode())
    or
    // The written content is also remotely controlled
    exists(DataFlow::Node dataSource |
      RemoteFileWriteDataFlow::flow(dataSource, s.getADataNode()) and
      dataSource.getLocation().getFile() = source.getNode().getLocation().getFile()
    )
  )
}
