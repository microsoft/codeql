import binary

from Cil::Method m
where m.getDeclaringType().getNamespace() = ["A", "B"]
select m.getDeclaringType().getFullName(), m.getName()
