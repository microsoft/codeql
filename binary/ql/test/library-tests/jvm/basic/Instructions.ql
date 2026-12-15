import binary

from Jvm::Instruction instr
where instr.getEnclosingMethod().getName() = "simpleMethod"
select instr.getOffset() as offset, instr.getMnemonic() as mnemonic,
  instr.getEnclosingMethod().getFullyQualifiedName() as method order by offset
