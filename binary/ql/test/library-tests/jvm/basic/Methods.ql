import binary

from Jvm::Method m
select m.getDeclaringType().getFullName() as className, m.getName() as methodName,
  m.getFullyQualifiedName() as fullyQualified
