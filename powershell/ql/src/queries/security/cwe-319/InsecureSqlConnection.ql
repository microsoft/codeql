/**
 * @name Insecure SQL connection
 * @description Connecting to SQL Server without enforcing encryption, or while trusting any
 *              server certificate, exposes credentials and data to interception.
 * @kind problem
 * @problem.severity error
 * @security-severity 7.5
 * @precision high
 * @id powershell/microsoft/public/insecure-sql-connection
 * @tags security
 *       external/cwe/cwe-319
 *       external/cwe/cwe-295
 *       external/cwe/cwe-327
 */

import powershell
import semmle.code.powershell.dataflow.DataFlow

/** Gets `e` with any surrounding parentheses removed. */
Expr stripParens(Expr e) {
  result = e and not e instanceof ParenExpr
  or
  result = stripParens(e.(ParenExpr).getExpr())
}

/** Gets the literal text of the string expression `e`. */
string getStringText(Expr e) {
  result = e.(StringConstExpr).getValueString()
  or
  result = e.(ExpandableStringExpr).getUnexpandedValue()
}

bindingset[s]
predicate setsEncryptOff(string s) {
  s.regexpMatch("(?is)(.*;)?\\s*encrypt\\s*=\\s*['\"]?(false|no|optional)\\b.*")
}

bindingset[s]
predicate setsTrustServerCertificate(string s) {
  s.regexpMatch("(?is)(.*;)?\\s*trust\\s*server\\s*certificate\\s*=\\s*['\"]?(true|yes)\\b.*")
}

bindingset[s]
predicate isConnectionStringWithoutEncrypt(string s) {
  s.regexpMatch("(?is)(.*;)?\\s*(server|data\\s*source|addr|address|network\\s*address)\\s*=.*") and
  not s.regexpMatch("(?is)(.*;)?\\s*encrypt\\s*=.*")
}

/** A SQL Server connection string literal that is insecure, possibly depending on the client. */
class InsecureConnectionString extends Expr {
  string text;

  InsecureConnectionString() {
    text = getStringText(this) and
    (
      setsEncryptOff(text) or
      setsTrustServerCertificate(text) or
      isConnectionStringWithoutEncrypt(text)
    )
  }

  /** Holds if this string is insecure even with clients that encrypt by default. */
  predicate isAlwaysInsecure() { setsEncryptOff(text) or setsTrustServerCertificate(text) }

  string getProblem() {
    setsEncryptOff(text) and result = "disables encryption"
    or
    not setsEncryptOff(text) and
    setsTrustServerCertificate(text) and
    result = "trusts the server certificate without validation"
    or
    isConnectionStringWithoutEncrypt(text) and
    not setsTrustServerCertificate(text) and
    result = "does not specify Encrypt=True"
  }
}

/** Holds if `name` is the lowercase name of a SQL Server connection type. */
bindingset[name]
predicate isSqlConnectionType(string name, boolean encryptsByDefault) {
  name.regexpMatch("(system\\.data\\.sqlclient\\.)?sqlconnection(stringbuilder)?") and
  encryptsByDefault = false
  or
  name.regexpMatch("microsoft\\.data\\.sqlclient\\.sqlconnection(stringbuilder)?") and
  encryptsByDefault = true
}

/** Gets the lowercase, possibly namespace-qualified, name of the type constructed by `oc`. */
string getQualifiedConstructedTypeName(ObjectCreation oc) {
  result = oc.getConstructedTypeExpr().(TypeNameExpr).getPossiblyQualifiedName().toLowerCase()
  or
  result = oc.(DotNetObjectCreation).getLowerCaseConstructedTypeName()
}

/** Gets the first constructor argument of the object creation `oc`. */
Expr getConstructorArgument(ObjectCreation oc) {
  result = oc.(ConstructorCall).getArgument(0)
  or
  exists(CmdCall newObject | newObject = oc |
    result = newObject.getNamedArgument("argumentlist")
    or
    not newObject.hasNamedArgument("argumentlist") and
    (
      newObject.hasNamedArgument("typename") and result = newObject.getPositionalArgument(0)
      or
      not newObject.hasNamedArgument("typename") and result = newObject.getPositionalArgument(1)
    )
  )
}

/** An expression used as a SQL Server connection string. */
class ConnectionStringSink extends Expr {
  boolean encryptsByDefault;

  ConnectionStringSink() {
    // new SqlConnection(cs) / new SqlConnectionStringBuilder(cs)
    exists(ObjectCreation oc |
      isSqlConnectionType(getQualifiedConstructedTypeName(oc), encryptsByDefault) and
      this = stripParens(getConstructorArgument(oc))
    )
    or
    // $conn.ConnectionString = cs: the client library is unknown
    exists(AssignStmt assign |
      assign.getLeftHandSide().(MemberExpr).memberNameMatches("ConnectionString") and
      this = assign.getRightHandSide() and
      encryptsByDefault = true
    )
    or
    // Invoke-Sqlcmd -ConnectionString cs
    exists(CmdCall call |
      call.getLowerCaseName() = "invoke-sqlcmd" and
      this = call.getNamedArgument("connectionstring") and
      encryptsByDefault = true
    )
  }

  predicate encryptsByDefault() { encryptsByDefault = true }
}

module InsecureConnectionStringConfig implements DataFlow::ConfigSig {
  predicate isSource(DataFlow::Node source) {
    source.asExpr().getExpr() instanceof InsecureConnectionString
  }

  predicate isSink(DataFlow::Node sink) { sink.asExpr().getExpr() instanceof ConnectionStringSink }
}

module InsecureConnectionStringFlow = DataFlow::Global<InsecureConnectionStringConfig>;

/** Holds if `qualifier` refers to a `SqlConnectionStringBuilder` object. */
predicate isConnectionStringBuilder(Expr qualifier) {
  exists(DataFlow::ObjectCreationNode oc, DataFlow::Node q |
    oc.getLowerCaseConstructedTypeName().matches("%sqlconnectionstringbuilder") and
    q.asExpr().getExpr() = qualifier and
    oc.(DataFlow::LocalSourceNode).flowsTo(q)
  )
}

predicate insecureSqlConnection(Ast alert, string msg) {
  // A connection string literal that flows to a SQL connection
  exists(
    InsecureConnectionStringFlow::PathNode source, InsecureConnectionStringFlow::PathNode sink,
    InsecureConnectionString cs, ConnectionStringSink cSink
  |
    InsecureConnectionStringFlow::flowPath(source, sink) and
    cs = source.getNode().asExpr().getExpr() and
    cSink = sink.getNode().asExpr().getExpr() and
    (cs.isAlwaysInsecure() or not cSink.encryptsByDefault()) and
    alert = cSink and
    msg = "This SQL connection string " + cs.getProblem() + "."
  )
  or
  // $builder.Encrypt = $false / $builder.TrustServerCertificate = $true
  exists(AssignStmt assign, MemberExpr target, boolean value |
    target = assign.getLeftHandSide() and
    isConnectionStringBuilder(target.getQualifier()) and
    value = assign.getRightHandSide().getValue().asBoolean() and
    alert = target and
    (
      target.memberNameMatches("Encrypt") and
      value = false and
      msg = "Setting Encrypt to $false disables encryption for this SQL connection."
      or
      target.memberNameMatches("TrustServerCertificate") and
      value = true and
      msg = "Setting TrustServerCertificate to $true disables server certificate validation."
    )
  )
  or
  // Invoke-Sqlcmd -Encrypt Optional / -TrustServerCertificate
  exists(CmdCall call, Expr arg |
    call.getLowerCaseName() = "invoke-sqlcmd" and
    alert = arg and
    (
      arg = call.getNamedArgument("encrypt") and
      arg.getValue().stringMatches("optional") and
      msg = "Invoke-Sqlcmd -Encrypt Optional does not enforce encryption."
      or
      arg = call.getNamedArgument("trustservercertificate") and
      not arg.getValue().asBoolean() = false and
      msg = "Invoke-Sqlcmd -TrustServerCertificate disables server certificate validation."
    )
  )
}

from Ast alert, string msg
where insecureSqlConnection(alert, msg)
select alert, msg
