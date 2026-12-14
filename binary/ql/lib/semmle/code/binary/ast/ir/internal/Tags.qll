private import Opcode
private import codeql.util.Boolean
private import semmle.code.binary.ast.internal.Instructions

newtype LocalVariableTag =
  CmpRegisterTag() or
  X86RegisterTag(X86::Register r) or
  StlocVarTag(int index) { any(Cil::StoreLocal stloc).getLocalVariableIndex() = index } or
  CilParameterVarTag(int index) { any(Cil::Parameter p).getIndex() = index } or
  JvmLocalVarTag(int index) {
    any(Jvm::LoadLocal load).getLocalVariableIndex() = index or
    any(Jvm::StoreLocal store).getLocalVariableIndex() = index
  } or
  JvmParameterVarTag(int index) { any(Jvm::Parameter p).getSlotIndex() = index }

string stringOfLocalVariableTag(LocalVariableTag tag) {
  tag = CmpRegisterTag() and
  result = "cmp_r"
  or
  exists(int index |
    tag = StlocVarTag(index) and
    result = "stloc_" + index.toString()
  )
  or
  exists(X86::Register r |
    tag = X86RegisterTag(r) and
    result = r.toString()
  )
  or
  exists(int index |
    tag = CilParameterVarTag(index) and
    result = "param_" + index.toString()
  )
  or
  exists(int index |
    tag = JvmLocalVarTag(index) and
    result = "jvm_local_" + index.toString()
  )
  or
  exists(int index |
    tag = JvmParameterVarTag(index) and
    result = "jvm_param_" + index.toString()
  )
}
