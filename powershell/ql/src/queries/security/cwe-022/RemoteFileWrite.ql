/**
 * @name Arbitrary file write with remotely-controlled path
 * @description Writing, overwriting or deleting a file at a path controlled by a remote user
 *              allows the user to tamper with arbitrary files.
 * @kind path-problem
 * @problem.severity error
 * @security-severity 7.5
 * @precision high
 * @id powershell/microsoft/public/remote-file-write
 * @tags security
 *       external/cwe/cwe-073
 *       external/cwe/cwe-434
 */

import powershell
import semmle.code.powershell.security.PathInjectionQuery
import RemoteFileWriteFlow::PathGraph

from RemoteFileWriteFlow::PathNode source, RemoteFileWriteFlow::PathNode sink, Sink sinkNode
where
  remoteFileWrite(source, sink) and
  sinkNode = sink.getNode()
select sinkNode, source, sink,
  "This path is used by a file system write operation (" + sinkNode.getSinkType() +
    ") and depends on a $@.", source.getNode(), source.getNode().(Source).getSourceType()
