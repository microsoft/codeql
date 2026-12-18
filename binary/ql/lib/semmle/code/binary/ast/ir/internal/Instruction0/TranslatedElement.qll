private import semmle.code.binary.ast.instructions
private import semmle.code.binary.ast.Location
private import codeql.controlflow.SuccessorType
private import semmle.code.binary.ast.ir.internal.Tags
private import InstructionTag
private import TempVariableTag
private import Instruction
private import semmle.code.binary.ast.ir.internal.Opcode as Opcode
private import codeql.util.Either
private import TranslatedInstruction
private import TranslatedOperand
private import Variable
private import codeql.util.Option
private import TranslatedFunction

class Opcode = Opcode::Opcode;

/**
 * Holds if the instruction `instr` should be translated into IR.
 */
private predicate shouldTranslateX86Instr(X86::Instruction instr) { any() }

/**
 * Holds if the operand `operand` should be translated into IR.
 */
private predicate shouldTranslateX86Operand(X86::Operand operand) {
  // If it has a target we will synthesize an instruction reference instruction
  // instead of translating the operand directly.
  not exists(operand.getUse().(X86::Jmp).getTarget())
}

/**
 * Holds if the instruction `instr` should be translated into IR.
 */
private predicate shouldTranslateCilInstr(Cil::Instruction instr) { any() }

/**
 * Holds if the method `m` should be translated into IR.
 */
private predicate shouldTranslateMethod(Cil::Method m) { any() }

/**
 * Holds if the parameter `p` should be translated into IR.
 */
private predicate shouldTranslateCilParameter(Cil::Parameter p) { any() }

private predicate shouldTranslatedCilType(Cil::Type t) { any() }

/**
 * Holds if the JVM instruction `instr` should be translated into IR.
 */
private predicate shouldTranslateJvmInstr(Jvm::Instruction instr) { any() }

/**
 * Holds if the JVM method `m` should be translated into IR.
 */
private predicate shouldTranslateJvmMethod(Jvm::Method m) { any() }

/**
 * Holds if the JVM parameter `p` should be translated into IR.
 */
private predicate shouldTranslateJvmParameter(Jvm::Parameter p) { any() }

/**
 * Holds if the JVM type `t` should be translated into IR.
 */
private predicate shouldTranslateJvmType(Jvm::Type t) { any() }

/**
 * The "base type" for all translated elements.
 *
 * To add support for a new instruction do the following:
 * - Define a new branch of this type.
 * - Add a new class in `TranslatedInstruction.qll` that extends `TranslatedInstruction` (or
 * a more specific subclass such as `TranslatedX86Instruction`. `TranslatedCilInstruction`, etc).
 * - Implement the abstract predicates required by the base class. Pay special attention to whether
 * you also need to implement certain predicates that have a default `none()` implementation. This
 * is necessary when you want to define a new temporary variable or local variable that is written
 * to by the instruction.
 */
newtype TTranslatedElement =
  TTranslatedX86Function(X86::Instruction entry) {
    shouldTranslateX86Instr(entry) and
    (
      entry = any(X86::Call call).getTarget()
      or
      entry instanceof X86::ProgramEntryInstruction
      or
      entry instanceof X86::ExportedEntryInstruction
    )
  } or
  TTranslatedCilMethod(Cil::Method m) { shouldTranslateMethod(m) } or
  TTranslatedX86SimpleBinaryInstruction(X86::Instruction instr) {
    shouldTranslateX86Instr(instr) and
    isSimpleBinaryInstruction(instr, _, _)
  } or
  TTranslatedX86ImmediateOperand(X86::ImmediateOperand op) { shouldTranslateX86Operand(op) } or
  TTranslatedX86RegisterOperand(X86::RegisterOperand reg) { shouldTranslateX86Operand(reg) } or
  TTranslatedX86MemoryOperand(X86::MemoryOperand mem) { shouldTranslateX86Operand(mem) } or
  TTranslatedX86Call(X86::Call call) { shouldTranslateX86Instr(call) } or
  TTranslatedX86Jmp(X86::Jmp jmp) { shouldTranslateX86Instr(jmp) and exists(jmp.getTarget()) } or
  TTranslatedX86Mov(X86::Mov mov) { shouldTranslateX86Instr(mov) } or
  TTranslatedX86Movsd(X86::Movsd mov) { shouldTranslateX86Instr(mov) } or
  TTranslatedX86Movq(X86::Movq mov) { shouldTranslateX86Instr(mov) } or
  TTranslatedX86Movss(X86::Movss mov) { shouldTranslateX86Instr(mov) } or
  TTranslatedX86Movzx(X86::Movzx mov) { shouldTranslateX86Instr(mov) } or
  TTranslatedX86Movsxd(X86::Movsxd mov) { shouldTranslateX86Instr(mov) } or
  TTranslatedX86Movsx(X86::Movsx mov) { shouldTranslateX86Instr(mov) } or
  TTranslatedX86Movdqu(X86::Movdqu mov) { shouldTranslateX86Instr(mov) } or
  TTranslatedX86Movdqa(X86::Movdqa mov) { shouldTranslateX86Instr(mov) } or
  TTranslatedX86Movaps(X86::Movaps mov) { shouldTranslateX86Instr(mov) } or
  TTranslatedX86Movups(X86::Movups mov) { shouldTranslateX86Instr(mov) } or
  TTranslatedX86Push(X86::Push push) { shouldTranslateX86Instr(push) } or
  TTranslatedX86Test(X86::Test test) { shouldTranslateX86Instr(test) } or
  TTranslatedX86ConditionalJump(X86::ConditionalJumpInstruction cjmp) {
    shouldTranslateX86Instr(cjmp)
  } or
  TTranslatedX86Cmp(X86::Cmp cmp) { shouldTranslateX86Instr(cmp) } or
  TTranslatedX86Lea(X86::Lea lea) { shouldTranslateX86Instr(lea) } or
  TTranslatedX86Pop(X86::Pop pop) { shouldTranslateX86Instr(pop) } or
  TTranslatedX86Ret(X86::Ret ret) { shouldTranslateX86Instr(ret) } or
  TTranslatedX86Dec(X86::Dec dec) { shouldTranslateX86Instr(dec) } or
  TTranslatedX86Inc(X86::Inc inc) { shouldTranslateX86Instr(inc) } or
  TTranslatedX86Nop(X86::Nop nop) { shouldTranslateX86Instr(nop) } or
  TTranslatedX86Bt(X86::Bt bt) { shouldTranslateX86Instr(bt) } or
  TTranslatedX86Btr(X86::Btr btr) { shouldTranslateX86Instr(btr) } or
  TTranslatedX86Neg(X86::Neg neg) { shouldTranslateX86Instr(neg) } or
  TTranslatedCilNop(Cil::Nop nop) { shouldTranslateCilInstr(nop) } or
  TTranslatedCilLdc(Cil::LoadConstant ldc) { shouldTranslateCilInstr(ldc) } or
  TTranslatedCilStloc(Cil::StoreLocal stloc) { shouldTranslateCilInstr(stloc) } or
  TTranslatedCilLdloc(Cil::LoadLocal ldloc) { shouldTranslateCilInstr(ldloc) } or
  TTranslatedCilUnconditionalBranch(Cil::UnconditionalBranchInstruction br) {
    shouldTranslateCilInstr(br)
  } or
  TTranslatedCilArithmeticInstruction(Cil::ArithmeticInstruction arith) {
    shouldTranslateCilInstr(arith)
  } or
  TTranslatedCilRelationalInstruction(Cil::RelationalInstruction rel) {
    shouldTranslateCilInstr(rel)
  } or
  TTranslatedCilBooleanBranchInstruction(Cil::BooleanBranchInstruction cbr) {
    shouldTranslateCilInstr(cbr)
  } or
  TTranslatedCilRet(Cil::Il_ret ret) { shouldTranslateCilInstr(ret) } or
  TTranslatedCilCall(Cil::Call call) { shouldTranslateCilInstr(call) } or
  TTranslatedCilLoadString(Cil::Ldstr ldstr) { shouldTranslateCilInstr(ldstr) } or
  TTranslatedCilParameter(Cil::Parameter param) { shouldTranslateCilParameter(param) } or
  TTranslatedCilLoadArg(Cil::LoadArgument ldstr) { shouldTranslateCilInstr(ldstr) } or
  TTranslatedCilLoadIndirect(Cil::LoadIndirectInstruction ldind) { shouldTranslateCilInstr(ldind) } or
  TTranslatedCilStoreIndirect(Cil::StoreIndirectInstruction stind) {
    shouldTranslateCilInstr(stind)
  } or
  TTranslatedCilType(Cil::Type type) { shouldTranslatedCilType(type) } or
  TTranslatedNewObject(Cil::Newobj newObj) { shouldTranslateCilInstr(newObj) } or
  TTranslatedDup(Cil::Dup dup) { shouldTranslateCilInstr(dup) } or
  TTranslatedCilStoreField(Cil::Stfld store) { shouldTranslateCilInstr(store) } or
  TTranslatedCilLoadField(Cil::Ldfld load) { shouldTranslateCilInstr(load) } or
  // JVM translated elements
  TTranslatedJvmMethod(Jvm::Method m) { shouldTranslateJvmMethod(m) } or
  TTranslatedJvmType(Jvm::Type t) { shouldTranslateJvmType(t) } or
  TTranslatedJvmParameter(Jvm::Parameter p) { shouldTranslateJvmParameter(p) } or
  TTranslatedJvmInvoke(Jvm::Invoke invoke) { shouldTranslateJvmInstr(invoke) } or
  TTranslatedJvmReturn(Jvm::Return ret) { shouldTranslateJvmInstr(ret) } or
  TTranslatedJvmLoadLocal(Jvm::LoadLocal load) { shouldTranslateJvmInstr(load) } or
  TTranslatedJvmStoreLocal(Jvm::StoreLocal store) { shouldTranslateJvmInstr(store) } or
  TTranslatedJvmBranch(Jvm::ConditionalBranch branch) { shouldTranslateJvmInstr(branch) } or
  TTranslatedJvmGoto(Jvm::UnconditionalBranch goto) { shouldTranslateJvmInstr(goto) } or
  TTranslatedJvmArithmetic(Jvm::ArithmeticInstruction arith) { shouldTranslateJvmInstr(arith) } or
  TTranslatedJvmFieldAccess(Jvm::FieldAccess field) { shouldTranslateJvmInstr(field) } or
  TTranslatedJvmNew(Jvm::New newObj) { shouldTranslateJvmInstr(newObj) } or
  TTranslatedJvmDup(Jvm::DupInstruction dup) { shouldTranslateJvmInstr(dup) } or
  TTranslatedJvmPop(Jvm::PopInstruction pop) { shouldTranslateJvmInstr(pop) } or
  TTranslatedJvmNop(Jvm::Nop nop) { shouldTranslateJvmInstr(nop) } or
  TTranslatedJvmLoadConstant(Jvm::LoadConstant ldc) { shouldTranslateJvmInstr(ldc) }

TranslatedElement getTranslatedElement(Element raw) {
  result.getRawElement() = raw and
  result.producesResult()
}

TranslatedInstruction getTranslatedInstruction(Element raw) {
  result.getRawElement() = raw and
  result.producesResult()
}

TranslatedCilInstruction getTranslatedCilInstruction(Cil::Instruction raw) {
  result.getRawElement() = raw and
  result.producesResult()
}

TranslatedJvmInstruction getTranslatedJvmInstruction(Jvm::Instruction raw) {
  result.getRawElement() = raw and
  result.producesResult()
}

abstract class TranslatedElement extends TTranslatedElement {
  /**
   * Holds if this translated element generated an instruction with opcode `opcode` that stores
   * the result of the instruction in `v` (unless `v.isNone()` holds. In that case the instruction
   * does not produce a result).
   *
   * To obtain the instruction of this `TranslatedElement`, use `this.getInstruction(tag)`.
   */
  abstract predicate hasInstruction(Opcode opcode, InstructionTag tag, Option<Variable>::Option v);

  /**
   * Holds if this translated elements generates a temporary variable with the given tag.
   *
   * The variable is "temporary" in the sense that two different translated elements may reuse
   * the `tag` and they will refer to different variables. This is unlike local variables, which
   * are unique per function.
   */
  predicate hasTempVariable(TempVariableTag tag) { none() }

  /**
   * Holds if this translated element generates a `CJump` instruction when given the tag `tag`, and
   * the condition kind of the jump is `kind`.
   */
  predicate hasJumpCondition(InstructionTag tag, Opcode::BinaryConditionKind kind) { none() }

  /**
   * Holds if this translated element generates a local variable with the given tag.
   */
  predicate hasLocalVariable(LocalVariableTag tag) { none() }

  /**
   * Gets the local variable with the given tag.
   */
  final Variable getLocalVariable(LocalVariableTag tag) {
    result = TLocalVariable(this.getEnclosingFunction(), tag)
  }

  /**
   * Gets the temporary variable with the given tag.
   */
  Variable getTempVariable(TempVariableTag tag) { result = TTempVariable(this, tag) }

  /**
   * Gets the instruction with the given tag.
   */
  final Instruction getInstruction(InstructionTag tag) { result = MkInstruction(this, tag) }

  /**
   * Gets the constant value of the instruction with the given tag. This `tag` must refer to
   * a constant instruction (that is, an instruction for which `hasInstruction(Opcode::Const, tag, _)`
   * holds.).
   */
  int getConstantValue(InstructionTag tag) { none() }

  /**
   * Gets the string constant of the instruction with the given tag. This `tag` must refer to
   * a string constant instruction (that is, an instruction for which `hasInstruction(Opcode::Const, tag, _)`
   * holds.)
   */
  string getStringConstant(InstructionTag tag) { none() }

  /**
   * Gets the external name referenced by the instruction with the given tag. This `tag` must refer to
   * an `ExternalRef` (that is, an instruction for which `hasInstruction(Opcode::ExternalRef, tag, _)`
   * holds.)
   */
  string getExternalName(InstructionTag tag) { none() }

  /**
   * Gets the parameter type signature for an external call with the given tag, e.g.
   * `(System.String,System.Int32)`. This `tag` must refer to an `ExternalRef` instruction.
   */
  string getExternalParamSignature(InstructionTag tag) { none() }

  /**
   * Gets the name of the field referenced by an instruction with the given tag. This `tag` must refer to
   * a `FieldAddress` instruction (that is, an instruction for which
   * `hasInstruction(Opcode::FieldAddress, tag, _)` holds.)
   */
  string getFieldName(InstructionTag tag) { none() }

  /**
   * Gets the raw element that this translated element is a translation of.
   *
   * This predicate is important for linking back to the original AST.
   */
  abstract Element getRawElement();

  /**
   * Gets the instruction that should be the successor of the instruction with the given tag
   * and successor type. The successor type what kind of successor it is. In 99% of the cases
   * this will be a `DirectSuccessor` (to represent that we proceed to the next instruction in
   * the normal control flow). In case of conditional jumps, this may also be an
   * `BooleanSuccessor` to represent that we may proceed to one of two different instructions
   * depending on the value of a condition.
   */
  abstract Instruction getSuccessor(InstructionTag tag, SuccessorType succType);

  /**
   * Gets the successor instruction of the given child translated element for the given successor type.
   * This predicate is rarely used for translating CIL instructions since they tend to not have children
   * (but rather have simple integer operands). For X86 instructions with complex operands (such as memory
   * operands) this predicate is used.
   */
  abstract Instruction getChildSuccessor(TranslatedElement child, SuccessorType succType);

  /**
   * Gets the variable referred to by the `operandTag` operand of the instruction with the given `tag`.
   * An operand _must_ refer to exactly 1 operand.
   */
  abstract Variable getVariableOperand(InstructionTag tag, OperandTag operandTag);

  /**
   * Holds if this is the translated element that produces the result of an instruction/operand. For a given
   * instruction there should be exactly one `TranslatedElement` for which:
   * 1. `getRawElement()` returns the instruction, and
   * 2. ``producesResult()`` holds.
   */
  abstract predicate producesResult();

  /**
   * Gets the variable that holds the result after executing the instruction represented by this
   * translated element.
   */
  abstract Variable getResultVariable();

  abstract string toString();

  abstract string getDumpId();

  /**
   * Gets the `TranslatedFunction` that is called when `tag` represents a call instruction.
   */
  TranslatedFunction getStaticCallTarget(InstructionTag tag) { none() }

  /**
   * Gets the enclosing translated function of this translated element.
   */
  abstract TranslatedFunction getEnclosingFunction();

  /** Gets the underlying element's location, if available. */
  abstract Location getRawLocation();

  /** Gets the location of this translated element, or an `EmptyLocation` if unmapped. */
  final Location getLocation() {
    if exists(this.getRawLocation())
    then result = this.getRawLocation()
    else result instanceof EmptyLocation
  }
}

/**
 * Holds if the translated element `te` has an instruction with the given `tag`.
 */
predicate hasInstruction(TranslatedElement te, InstructionTag tag) { te.hasInstruction(_, tag, _) }

/**
 * Holds if the translated element `te` has a temporary variable with the given `tag`.
 */
predicate hasTempVariable(TranslatedElement te, TempVariableTag tag) { te.hasTempVariable(tag) }

/**
 * Holds if the translated element `te` has a local variable with the given `tag`.
 */
predicate hasLocalVariable(TranslatedFunction tf, LocalVariableTag tag) {
  exists(TranslatedElement te |
    te.getEnclosingFunction() = tf and
    te.hasLocalVariable(tag)
  )
}
