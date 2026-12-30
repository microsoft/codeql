/**
 * @name Unsafe Json.NET TypeNameHandling without a SerializationBinder
 * @description Deserializing JSON with a TypeNameHandling setting other than None and no
 *              SerializationBinder lets an attacker choose the types that are instantiated,
 *              which can lead to remote code execution.
 * @kind problem
 * @problem.severity error
 * @security-severity 9.8
 * @precision high
 * @id powershell/microsoft/public/unsafe-type-name-handling
 * @tags security
 *       external/cwe/cwe-502
 */

import powershell
import JsonNet

from JsonSerializerSettingsCreation settings, Expr value
where
  value = settings.getAnUnsafeTypeNameHandlingValue() and
  not settings.hasBinder() and
  not settings.isInlineSerializationSettings()
select value,
  "This TypeNameHandling value is unsafe because $@ has no SerializationBinder to restrict the types that can be deserialized.",
  settings.asExpr().getExpr(), "this Json.NET serializer configuration"
