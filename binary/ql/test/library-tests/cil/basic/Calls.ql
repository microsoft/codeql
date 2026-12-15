import binary

from Cil::Call call
select call.getEnclosingMethod().getFullyQualifiedName() as caller, call.getOffset() as offset,
  call.getExternalName() as target, call.getNumberOfArguments() as argCount
