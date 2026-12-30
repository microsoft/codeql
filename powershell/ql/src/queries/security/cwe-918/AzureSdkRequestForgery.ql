/**
 * @name Server-side request forgery through an Azure SDK client
 * @description Creating an Azure SDK client or calling an Az cmdlet with an endpoint that is
 *              controlled by a remote user allows the user to redirect authenticated Azure
 *              requests, and the tokens they carry, to a host of their choice.
 * @kind path-problem
 * @problem.severity error
 * @security-severity 9.1
 * @precision medium
 * @id powershell/microsoft/public/azure-ssrf
 * @tags security
 *       external/cwe/cwe-918
 */

import powershell
import semmle.code.powershell.security.RequestForgeryQuery
import AzureSdkRequestForgeryFlow::PathGraph

from
  AzureSdkRequestForgeryFlow::PathNode source, AzureSdkRequestForgeryFlow::PathNode sink,
  Source sourceNode
where
  AzureSdkRequestForgeryFlow::flowPath(source, sink) and
  sourceNode = source.getNode()
select sink.getNode(), source, sink,
  "The Azure endpoint used by this " + sink.getNode().(AzureSdkSink).getSinkType() +
    " depends on a $@.", sourceNode, sourceNode.getSourceType()
