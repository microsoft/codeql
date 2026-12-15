import binary

from Cil::BranchInstruction branch
select branch.getEnclosingMethod().getFullyQualifiedName() as method, branch.getOffset() as offset,
  branch.toString() as instruction, branch.getABranchTarget().getOffset() as targetOffset
