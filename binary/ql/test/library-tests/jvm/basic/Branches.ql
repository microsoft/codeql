import binary

from Jvm::Branch branch
select branch.getEnclosingMethod().getFullyQualifiedName() as method, branch.getOffset() as offset,
  branch.getMnemonic() as branchType, branch.getBranchTarget() as targetOffset
