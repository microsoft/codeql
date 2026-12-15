import binary

from Cil::Instruction instr
where instr.getEnclosingMethod().getName() = "SimpleMethod"
select instr.getOffset() as offset, instr.toString() as instruction
