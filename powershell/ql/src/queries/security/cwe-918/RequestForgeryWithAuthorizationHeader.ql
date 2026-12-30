/**
 * @name Server-side request forgery with credentials
 * @description Making a request that carries an Authorization header or credentials to a URL
 *              that is controlled by a remote user may leak the credentials to the user.
 * @kind path-problem
 * @problem.severity error
 * @security-severity 9.1
 * @precision high
 * @id powershell/microsoft/public/ssrf-with-authorization-header
 * @tags security
 *       external/cwe/cwe-918
 */

import powershell
import semmle.code.powershell.security.RequestForgeryQuery
import RequestForgeryFlow::PathGraph

from
  RequestForgeryFlow::PathNode source, RequestForgeryFlow::PathNode sink, Source sourceNode,
  string kind
where
  RequestForgeryFlow::flowPath(source, sink) and
  sourceNode = source.getNode() and
  kind = min(string k | sink.getNode().(Sink).hasCredentials(k))
select sink.getNode(), source, sink,
  "The URL of this request, which sends " + kind + ", depends on a $@.", sourceNode,
  sourceNode.getSourceType()
