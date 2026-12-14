import binary

from Cil::Method m
select m.getDeclaringType().getFullName() as type, m.getName() as name,
  m.getParamSignature() as paramSignature
