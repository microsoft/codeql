/**
 * @name Unsafe Json.NET TypeNameHandling with an insecure SerializationBinder
 * @description A SerializationBinder that resolves the type name from the JSON payload without
 *              validating it does not prevent an attacker from instantiating arbitrary types
 *              when TypeNameHandling is enabled, which can lead to remote code execution.
 * @kind problem
 * @problem.severity error
 * @security-severity 9.8
 * @precision high
 * @id powershell/microsoft/public/unsafe-type-name-handling-insecure-binder
 * @tags security
 *       external/cwe/cwe-502
 */

import powershell
import JsonNet

/** Holds if the lowercase type name `name` refers to a Json.NET-compatible binder base type. */
bindingset[name]
predicate isBinderBaseTypeName(string name) {
  typeNameMatches(name,
    [
      "newtonsoft.json.serialization.iserializationbinder",
      "newtonsoft.json.serialization.defaultserializationbinder",
      "system.runtime.serialization.serializationbinder"
    ])
}

/** A PowerShell class that implements a serialization binder, directly or via another class. */
class BinderClass extends TypeDefinitionStmt {
  BinderClass() {
    exists(string base | base = this.getABaseType().getName().toLowerCase() |
      isBinderBaseTypeName(base)
      or
      base = any(BinderClass c).getLowerCaseName()
    )
  }

  /** Gets the `BindToType` method defined by this class. */
  Method getBindToType() { result = this.getAMethod() and result.getLowerCaseName() = "bindtotype" }
}

/**
 * Holds if `n` is, or contains, an expression whose value is derived from the parameter `p`,
 * possibly through assignments to local variables.
 */
predicate derivesFrom(Ast n, Parameter p) {
  n.(VarReadAccess).getVariable() = p
  or
  derivesFrom(n.getAChild(), p)
  or
  exists(AssignStmt assign, Variable v |
    n.(VarReadAccess).getVariable() = v and
    assign.getLeftHandSide().(VarAccess).getVariable() = v and
    derivesFrom(assign.getRightHandSide(), p)
  )
}

/**
 * Holds if `m` is a `BindToType(assemblyName, typeName)` implementation that returns a type
 * derived from the requested type name on every path, without throwing an exception,
 * returning `$null`, or delegating to another binder.
 */
predicate isUnvalidatedBindToType(Method m) {
  exists(Parameter typeName | typeName = m.getParameter(1) |
    exists(ReturnStmt ret | ret.getParent+() = m) and
    forall(ReturnStmt ret | ret.getParent+() = m | derivesFrom(ret.getPipeline(), typeName)) and
    not exists(ThrowStmt throw | throw.getParent+() = m) and
    not exists(InvokeMemberExpr call, ReturnStmt ret |
      ret.getParent+() = m and
      call.getParent*() = ret.getPipeline() and
      call.getLowerCaseName() = "bindtotype"
    )
  )
}

/**
 * Holds if `binder` evaluates to an insecure binder, where `def` is the element that
 * explains why (the unvalidated `BindToType` method, or the binder creation itself) and
 * `description` describes it.
 */
predicate isInsecureBinder(Expr binder, Ast def, string description) {
  exists(DataFlow::Node source, DataFlow::Node sink, ObjectCreation oc, string typeName |
    oc = source.asExpr().getExpr() and
    sink.asExpr().getExpr() = stripParens(binder) and
    DataFlow::localFlow(source, sink) and
    typeName = getQualifiedConstructedTypeName(oc)
  |
    typeNameMatches(typeName, "newtonsoft.json.serialization.defaultserializationbinder") and
    def = oc and
    description = "DefaultSerializationBinder"
    or
    exists(BinderClass c |
      c.getLowerCaseName() = typeName and
      def = c.getBindToType() and
      isUnvalidatedBindToType(def) and
      description = c.getLowerCaseName() + ".BindToType"
    )
  )
}

from JsonSerializerSettingsCreation settings, Expr tnh, Expr binder, Ast def, string description
where
  tnh = settings.getAnUnsafeTypeNameHandlingValue() and
  binder = settings.getABinderValue() and
  isInsecureBinder(binder, def, description) and
  not settings.isInlineSerializationSettings()
select binder,
  "This SerializationBinder does not validate the requested type ($@), so it does not prevent unsafe deserialization with $@.",
  def, description, tnh, "this TypeNameHandling value"
