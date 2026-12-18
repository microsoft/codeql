import semmle.code.binary.ast.ir.IR

from Instruction i
where not i.getLocation() instanceof EmptyLocation
select i
