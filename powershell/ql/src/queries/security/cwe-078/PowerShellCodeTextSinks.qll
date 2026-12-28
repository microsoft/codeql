/** Recognizes text parsed or evaluated as PowerShell code by selected APIs. */

private import powershell
private import semmle.code.powershell.ApiGraphs
private import semmle.code.powershell.Frameworks
private import semmle.code.powershell.dataflow.DataFlow

/** Gets the explicitly named code argument of `call`, if any. */
private DataFlow::Node getNamedCommandArgument(DataFlow::CallNode call) {
  result = call.getNamedArgument(["c", "co", "com", "comm", "comma", "comman", "command"])
}

/** Gets the command text supplied to a call to Invoke-Expression. */
private DataFlow::Node getAnInvokeExpressionCommand() {
  exists(DataFlow::CallNode call |
    call =
      ModelOutput::getATypeNode("microsoft.powershell.utility!")
          .getMethod(["invoke-expression", "iex"])
          .asCall() and
    call.getCallNode().getExpr() instanceof CmdCall
  |
    result = getNamedCommandArgument(call)
    or
    not exists(getNamedCommandArgument(call)) and
    (
      result = call.getPositionalArgument(0)
      or
      not exists(call.getPositionalArgument(0)) and
      result = DataFlow::exprNode(call.getCallNode().getPipelineArgument())
    )
  )
}

/** Gets an InvokeCommand object reached through the automatic `$ExecutionContext` variable. */
private API::Node getACommandInvocation() {
  exists(API::Node context | context = API::getTopLevelMember("executioncontext") |
    result = context.getMember("invokecommand")
    or
    result = context.getMember("sessionstate").getMember("invokecommand")
  )
}

/** Gets an input parsed or evaluated as PowerShell code by a modeled API. */
DataFlow::Node getAPowerShellCodeTextSink() {
  result = getAnInvokeExpressionCommand()
  or
  result =
    ModelOutput::getATypeNode("system.management.automation.scriptblock!")
        .getMethod("create")
        .getArgument(0)
        .asSink()
  or
  result =
    ModelOutput::getATypeNode("system.management.automation.powershell")
        .getMethod("addscript")
        .getArgument(0)
        .asSink()
  or
  exists(API::Node invocation | invocation = getACommandInvocation() |
    result = invocation.getMethod(["newscriptblock", "expandstring"]).getArgument(0).asSink()
    or
    // InvokeScript also accepts a ScriptBlock in overloads with two or more
    // arguments. Only a single-argument call unambiguously takes script text.
    exists(DataFlow::CallNode call |
      call = invocation.getMethod("invokescript").asCall() and
      not exists(call.getArgument(1)) and
      result = call.getArgument(0)
    )
  )
}
