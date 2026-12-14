import binary

from Jvm::Invoke invoke
select invoke.getEnclosingMethod().getFullyQualifiedName() as caller,
  invoke.getMnemonic() as invokeType, invoke.getCallTarget() as target,
  invoke.getNumberOfArguments() as argCount
