private import semmle.code.binary.ast.Location
private import semmle.code.binary.ast.instructions
private import TranslatedElement
private import codeql.util.Option
private import semmle.code.binary.ast.ir.internal.Opcode as Opcode
private import Variable
private import Instruction
private import TranslatedInstruction
private import semmle.code.binary.ast.ir.internal.Tags
private import InstructionTag
private import codeql.controlflow.SuccessorType

abstract class TranslatedFunction extends TranslatedElement {
  final override predicate producesResult() { none() }

  final override Variable getResultVariable() { none() }

  final override Variable getVariableOperand(InstructionTag tag, OperandTag operandTag) { none() }

  final FunEntryInstruction getEntry() { result = this.getInstruction(FunEntryTag()) }

  final override predicate hasInstruction(
    Opcode opcode, InstructionTag tag, Option<Variable>::Option v
  ) {
    opcode instanceof Opcode::FunEntry and
    tag = FunEntryTag() and
    v.isNone()
    or
    this.hasBodyInstruction(opcode, tag, v)
  }

  final override Instruction getSuccessor(InstructionTag tag, SuccessorType succType) {
    tag = FunEntryTag() and
    succType instanceof DirectSuccessor and
    result = this.getBodyEntry()
    or
    result = this.getBodySuccessor(tag, succType)
  }

  abstract predicate hasBodyInstruction(
    Opcode opcode, InstructionTag tag, Option<Variable>::Option v
  );

  abstract Instruction getBodyEntry();

  abstract Instruction getBodySuccessor(InstructionTag tag, SuccessorType succType);

  abstract string getName();

  /** Gets the parenthesized parameter type signature, e.g. `(System.String,System.Int32)`. */
  abstract string getParamSignature();

  final override string toString() { result = "Translation of " + this.getName() }

  abstract predicate isProgramEntryPoint();

  abstract predicate isPublic();

  final override string getDumpId() { result = this.getName() }

  final override TranslatedFunction getEnclosingFunction() { result = this }

  abstract predicate hasOrdering(LocalVariableTag tag, int ordering);
}

TranslatedFunction getTranslatedFunction(Element raw) { result.getRawElement() = raw }

class TranslatedX86Function extends TranslatedFunction, TTranslatedX86Function {
  X86::Instruction entry;

  TranslatedX86Function() { this = TTranslatedX86Function(entry) }

  override Element getRawElement() { result = entry }

  override predicate hasBodyInstruction(
    Opcode opcode, InstructionTag tag, Option<Variable>::Option v
  ) {
    tag = InitStackPtrTag() and
    opcode instanceof Opcode::Init and
    v.asSome() = this.getLocalVariable(X86RegisterTag(any(X86::RspRegister sp)))
    or
    tag = InitFramePtrTag() and
    opcode instanceof Opcode::Init and
    v.asSome() = this.getLocalVariable(X86RegisterTag(any(X86::RbpRegister fp)))
  }

  override Instruction getBodySuccessor(InstructionTag tag, SuccessorType succType) {
    tag = InitFramePtrTag() and
    succType instanceof DirectSuccessor and
    result = this.getInstruction(InitStackPtrTag())
    or
    tag = InitStackPtrTag() and
    succType instanceof DirectSuccessor and
    result = getTranslatedInstruction(entry).getEntry()
  }

  override predicate hasLocalVariable(LocalVariableTag tag) {
    tag = X86RegisterTag(any(X86::RspRegister sp))
    or
    tag = X86RegisterTag(any(X86::RbpRegister fp))
  }

  override Instruction getChildSuccessor(TranslatedElement child, SuccessorType succType) { none() }

  final override Instruction getBodyEntry() { result = this.getInstruction(InitFramePtrTag()) }

  final override string getName() {
    if this.isProgramEntryPoint()
    then result = "Program_entry_function"
    else
      if this.isPublic()
      then result = "Exported_function_" + entry.getIndex()
      else result = "Function_" + entry.getIndex()
  }

  final override predicate isProgramEntryPoint() { entry instanceof X86::ProgramEntryInstruction }

  final override predicate isPublic() { entry instanceof X86::ExportedEntryInstruction }

  // x86 does not have parameter type signatures
  final override string getParamSignature() { result = "*" }

  final override predicate hasOrdering(LocalVariableTag tag, int ordering) {
    exists(X86::Register r | tag = X86RegisterTag(r) |
      // TODO: This hardcodes X64 calling convention for Windows
      r = any(X86::RcxRegister rcx).getASubRegister*() and ordering = 0
      or
      r = any(X86::RdxRegister rdx).getASubRegister*() and ordering = 1
      or
      r = any(X86::R8Register r8).getASubRegister*() and ordering = 2
      or
      r = any(X86::R9Register r9).getASubRegister*() and ordering = 3
    )
  }

  final override Location getRawLocation() { result = entry.getLocation() }
}

class TranslatedCilParameter extends TranslatedElement, TTranslatedCilParameter {
  Cil::Parameter p;

  TranslatedCilParameter() { this = TTranslatedCilParameter(p) }

  override Element getRawElement() { result = p }

  final override Location getRawLocation() { result = p.getLocation() }

  override Variable getResultVariable() { none() }

  override TranslatedFunction getEnclosingFunction() {
    result = getTranslatedFunction(p.getMethod())
  }

  override predicate hasInstruction(Opcode opcode, InstructionTag tag, Option<Variable>::Option v) {
    opcode instanceof Opcode::Init and
    tag = SingleTag() and
    v.asSome() = this.getLocalVariable(CilParameterVarTag(p.getIndex()))
  }

  override predicate hasLocalVariable(LocalVariableTag tag) {
    tag = CilParameterVarTag(p.getIndex())
  }

  override string getDumpId() { result = p.getName() }

  override string toString() { result = "Translation of " + p.getName() }

  override Variable getVariableOperand(InstructionTag tag, OperandTag operandTag) { none() }

  override predicate producesResult() { any() }

  final override Instruction getSuccessor(InstructionTag tag, SuccessorType succType) {
    tag = SingleTag() and
    result = this.getEnclosingFunction().getChildSuccessor(this, succType)
  }

  final override Instruction getChildSuccessor(TranslatedElement child, SuccessorType succType) {
    none()
  }

  Instruction getEntry() { result = this.getInstruction(SingleTag()) }
}

private TranslatedCilParameter getTranslatedParameter(Cil::Parameter p) {
  result.getRawElement() = p and
  result.producesResult()
}

class TranslatedCilMethod extends TranslatedFunction, TTranslatedCilMethod {
  Cil::Method method;

  TranslatedCilMethod() { this = TTranslatedCilMethod(method) }

  override Element getRawElement() { result = method }

  final override Location getRawLocation() { result = method.getLocation() }

  override predicate hasBodyInstruction(
    Opcode opcode, InstructionTag tag, Option<Variable>::Option v
  ) {
    none()
  }

  override Instruction getBodySuccessor(InstructionTag tag, SuccessorType succType) { none() }

  private TranslatedCilParameter getParameter(int index) {
    result = getTranslatedParameter(method.getParameter(index))
  }

  override Instruction getChildSuccessor(TranslatedElement child, SuccessorType succType) {
    exists(int index |
      child = this.getParameter(index) and
      succType instanceof DirectSuccessor
    |
      result = this.getParameter(index + 1).getEntry()
      or
      not exists(this.getParameter(index + 1)) and
      result = getTranslatedInstruction(method.getInstruction(0)).getEntry()
    )
  }

  override string getName() { result = method.getName() }

  override string getParamSignature() { result = method.getParamSignature() }

  override predicate isProgramEntryPoint() { none() }

  override predicate isPublic() { method.isPublic() }

  override Instruction getBodyEntry() {
    result = this.getParameter(0).getEntry()
    or
    not exists(this.getParameter(0)) and
    result = getTranslatedInstruction(method.getInstruction(0)).getEntry()
  }

  final override predicate hasOrdering(LocalVariableTag tag, int ordering) {
    none() // I don't think we need to do anything here?
  }
}

// ============================================================================
// JVM Translated Elements
// ============================================================================
class TranslatedJvmParameter extends TranslatedElement, TTranslatedJvmParameter {
  Jvm::Parameter p;

  TranslatedJvmParameter() { this = TTranslatedJvmParameter(p) }

  override Element getRawElement() { result = p }

  final override Location getRawLocation() { result = p.getLocation() }

  override Variable getResultVariable() { none() }

  override TranslatedFunction getEnclosingFunction() {
    result = getTranslatedFunction(p.getMethod())
  }

  override predicate hasInstruction(Opcode opcode, InstructionTag tag, Option<Variable>::Option v) {
    opcode instanceof Opcode::Init and
    tag = SingleTag() and
    v.asSome() = this.getLocalVariable(JvmParameterVarTag(p.getSlotIndex()))
  }

  override predicate hasLocalVariable(LocalVariableTag tag) {
    tag = JvmParameterVarTag(p.getSlotIndex())
  }

  override string getDumpId() { result = p.getName() }

  override string toString() { result = "Translation of " + p.getName() }

  override Variable getVariableOperand(InstructionTag tag, OperandTag operandTag) { none() }

  override predicate producesResult() { any() }

  final override Instruction getSuccessor(InstructionTag tag, SuccessorType succType) {
    tag = SingleTag() and
    result = this.getEnclosingFunction().getChildSuccessor(this, succType)
  }

  final override Instruction getChildSuccessor(TranslatedElement child, SuccessorType succType) {
    none()
  }

  Instruction getEntry() { result = this.getInstruction(SingleTag()) }
}

private TranslatedJvmParameter getTranslatedJvmParameter(Jvm::Parameter p) {
  result.getRawElement() = p and
  result.producesResult()
}

class TranslatedJvmMethod extends TranslatedFunction, TTranslatedJvmMethod {
  Jvm::Method method;

  TranslatedJvmMethod() { this = TTranslatedJvmMethod(method) }

  override Element getRawElement() { result = method }

  final override Location getRawLocation() { result = method.getLocation() }

  override predicate hasBodyInstruction(
    Opcode opcode, InstructionTag tag, Option<Variable>::Option v
  ) {
    none()
  }

  override Instruction getBodySuccessor(InstructionTag tag, SuccessorType succType) { none() }

  private TranslatedJvmParameter getParameter(int index) {
    result = getTranslatedJvmParameter(method.getParameter(index))
  }

  override Instruction getChildSuccessor(TranslatedElement child, SuccessorType succType) {
    exists(int index |
      child = this.getParameter(index) and
      succType instanceof DirectSuccessor
    |
      result = this.getParameter(index + 1).getEntry()
      or
      not exists(this.getParameter(index + 1)) and
      result = getTranslatedJvmInstruction(method.getInstruction(0)).getEntry()
    )
  }

  override string getName() { result = method.getName() }

  override string getParamSignature() { result = method.getParamSignature() }

  override predicate isProgramEntryPoint() { none() }

  override predicate isPublic() { method.isPublic() }

  override Instruction getBodyEntry() {
    result = this.getParameter(0).getEntry()
    or
    not exists(this.getParameter(0)) and
    result = getTranslatedJvmInstruction(method.getInstruction(0)).getEntry()
  }

  final override predicate hasOrdering(LocalVariableTag tag, int ordering) {
    tag = JvmParameterVarTag(ordering)
  }
}
