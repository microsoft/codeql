/**
 * @name Disabled TLS certificate validation
 * @description Disabling or bypassing server certificate validation allows an attacker to
 *              intercept and tamper with TLS-protected traffic.
 * @kind problem
 * @problem.severity error
 * @security-severity 7.5
 * @precision high
 * @id powershell/microsoft/public/disabled-certificate-validation
 * @tags security
 *       external/cwe/cwe-295
 */

import powershell

/** Gets `e` with any surrounding parentheses or type conversions removed. */
Expr stripConversions(Expr e) {
  result = e and not e instanceof ParenExpr and not e instanceof ConvertExpr
  or
  result = stripConversions(e.(ParenExpr).getExpr())
  or
  result = stripConversions(e.(ConvertExpr).getExpr())
}

/** Holds if `e` is the literal `$true`. */
predicate isTrueLiteral(Expr e) { stripConversions(e).(BoolLiteral).getBoolValue() = true }

/** Holds if `e` only checks that a value (such as the certificate) is not `$null`. */
predicate isPresenceOnlyCheck(Expr e) {
  exists(BinaryExpr cmp | cmp = stripConversions(e) |
    (cmp instanceof NeExpr or cmp instanceof CNeExpr) and
    cmp.getAnOperand() instanceof NullLiteral
  )
}

/** Holds if `e` is a value produced as output by the script block `sb`. */
predicate isOutputOf(ScriptBlock sb, Expr e) {
  exists(ReturnStmt ret | ret.getEnclosingScope() = sb and e = ret.getPipeline())
  or
  exists(ExprStmt stmt |
    stmt.getEnclosingScope() = sb and
    e = stmt.getExpr() and
    not e instanceof CallExpr
  )
}

/**
 * Holds if the script block `sb` always accepts the certificate: every value it outputs is
 * `$true` or a check that only ensures a certificate is present.
 */
predicate alwaysAccepts(ScriptBlock sb) {
  exists(Expr e | isOutputOf(sb, e)) and
  forall(Expr e | isOutputOf(sb, e) | isTrueLiteral(e) or isPresenceOnlyCheck(e))
}

/** Holds if `e` is a reference to `HttpClientHandler.DangerousAcceptAnyServerCertificateValidator`. */
predicate isDangerousAcceptAnyValidator(Expr e) {
  stripConversions(e).(MemberExpr).memberNameMatches("DangerousAcceptAnyServerCertificateValidator")
}

/** A write to a property that controls server certificate validation. */
class CertificateValidationCallbackWrite extends AssignStmt {
  MemberExpr target;

  CertificateValidationCallbackWrite() {
    target = this.getLeftHandSide() and
    target.getLowerCaseMemberName() =
      [
        "servercertificatevalidationcallback", "servercertificatecustomvalidationcallback",
        "remotecertificatevalidationcallback"
      ]
  }

  MemberExpr getTarget() { result = target }
}

/** Gets the display name of a certificate-check switch parameter. */
string getSwitchDisplayName(string param) {
  param = "skipcertificatecheck" and result = "SkipCertificateCheck"
  or
  param = "skipcacheck" and result = "SkipCACheck"
  or
  param = "skipcncheck" and result = "SkipCNCheck"
}

/** Holds if `alert` disables certificate validation, described by `msg`. */
predicate disablesCertificateValidation(Ast alert, string msg) {
  // Web cmdlets and WinRM session options with certificate-check switches enabled
  exists(CmdCall call, string param, Expr arg |
    (
      call.getLowerCaseName() = ["invoke-webrequest", "invoke-restmethod", "iwr", "irm"] and
      param = "skipcertificatecheck"
      or
      call.getLowerCaseName() = ["new-pssessionoption", "new-wsmansessionoption"] and
      param = ["skipcacheck", "skipcncheck"]
    ) and
    arg = call.getNamedArgument(param) and
    not arg.getValue().asBoolean() = false and
    alert = arg and
    msg = "The -" + getSwitchDisplayName(param) + " switch disables server certificate validation."
  )
  or
  // Callbacks that accept every certificate
  exists(CertificateValidationCallbackWrite write, Expr rhs |
    rhs = stripConversions(write.getRightHandSide()) and
    alert = write.getTarget() and
    (
      alwaysAccepts(rhs.(ScriptBlockExpr).getBody()) and
      msg = "This certificate validation callback accepts every server certificate."
      or
      isDangerousAcceptAnyValidator(rhs) and
      msg = "DangerousAcceptAnyServerCertificateValidator accepts every server certificate."
    )
  )
  or
  // Legacy ICertificatePolicy, used almost exclusively to trust all certificates
  exists(AssignStmt write, MemberExpr target |
    target = write.getLeftHandSide() and
    target.memberNameMatches("CertificatePolicy") and
    target.getQualifier().(TypeNameExpr).getLowerCaseName() = "servicepointmanager" and
    not stripConversions(write.getRightHandSide()) instanceof NullLiteral and
    alert = target and
    msg = "Replacing ServicePointManager.CertificatePolicy overrides server certificate validation."
  )
}

from Ast alert, string msg
where disablesCertificateValidation(alert, msg)
select alert, msg
