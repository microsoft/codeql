/**
 * @name Server-side request forgery
 * @description Making a network request to a URL that is controlled by a remote user
 *              allows the user to make the server send requests to arbitrary hosts,
 *              including internal services and cloud metadata endpoints.
 * @kind path-problem
 * @problem.severity error
 * @security-severity 9.1
 * @precision high
 * @id powershell/microsoft/public/ssrf
 * @tags security
 *       external/cwe/cwe-918
 */

import powershell
import semmle.code.powershell.security.RequestForgeryQuery
import RequestForgeryFlow::PathGraph

from RequestForgeryFlow::PathNode source, RequestForgeryFlow::PathNode sink, Source sourceNode
where
  RequestForgeryFlow::flowPath(source, sink) and
  sourceNode = source.getNode()
select sink.getNode(), source, sink, "The URL of this request depends on a $@.", sourceNode,
  sourceNode.getSourceType()
