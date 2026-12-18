private import binary

class Field extends @field {
  string toString() { result = this.getName() }

  string getName() { fields(this, result, _) }

  Type getDeclaringType() { fields(this, _, result) }

  Location getLocation() { none() } // TODO: Extract
}

/**
 * A CIL type (class, struct, interface, etc.).
 */
class Type extends @type {
  string toString() { result = this.getName() }

  /** Gets the full name of this type (e.g., "System.Collections.Generic.List`1"). */
  string getFullName() { types(this, result, _, _) }

  /** Gets the namespace of this type (e.g., "System.Collections.Generic"). */
  string getNamespace() { types(this, _, result, _) }

  /** Gets the simple name of this type (e.g., "List`1"). */
  string getName() { types(this, _, _, result) }

  /** Gets a method declared in this type. */
  Method getAMethod() { result.getDeclaringType() = this }

  /** Gets a field declared by this type. */
  Field getAField() { result.getDeclaringType() = this }

  Location getLocation() { none() } // TODO: Extract
}

/** A local variable defined in a CIL method body. */
class Variable extends @il_local_variable {
  string toString() { result = "local_" + this.getIndex().toString() }

  /** Gets the method that defines this local variable. */
  Method getMethod() { il_local_variable(this, result, _, _) }

  /** Gets the index of this local variable in the method's local variable list. */
  int getIndex() { il_local_variable(this, _, result, _) }

  /** Gets the type name of this local variable. */
  string getTypeName() { il_local_variable(this, _, _, result) }
}

class Parameter instanceof @il_parameter {
  string toString() { result = this.getName() }

  Method getMethod() { il_parameter(this, result, _, _) }

  int getIndex() { il_parameter(this, _, result, _) }

  string getName() { il_parameter(this, _, _, result) }

  Location getLocation() { none() } // TODO: Extract
}

class Method extends @method {
  string getName() { methods(this, result, _, _) }

  string toString() { result = this.getName() }

  private string getSignature() { methods(this, _, result, _) }

  predicate isVoid() {
    this.getSignature().matches("Void%") // TODO: Don't use string parsing here
  }

  /** Gets the raw ECMA-335 MethodAttributes flags for this method. */
  int getAccessFlags() { cil_method_access_flags(this, result) }

  /** Holds if this method is public. */
  predicate isPublic() {
    // MemberAccessMask is 0x0007, Public is 0x0006
    this.getAccessFlags().bitAnd(7) = 6
  }

  /** Holds if this method is private. */
  predicate isPrivate() {
    // Private is 0x0001
    this.getAccessFlags().bitAnd(7) = 1
  }

  /** Holds if this method is protected (family). */
  predicate isProtected() {
    // Family is 0x0004
    this.getAccessFlags().bitAnd(7) = 4
  }

  /** Holds if this method is internal (assembly). */
  predicate isInternal() {
    // Assembly is 0x0003
    this.getAccessFlags().bitAnd(7) = 3
  }

  /** Holds if this method is static. */
  predicate isStatic() {
    // Static is 0x0010
    this.getAccessFlags().bitAnd(16) != 0
  }

  /** Holds if this method is final (sealed). */
  predicate isFinal() {
    // Final is 0x0020
    this.getAccessFlags().bitAnd(32) != 0
  }

  /** Holds if this method is virtual. */
  predicate isVirtual() {
    // Virtual is 0x0040
    this.getAccessFlags().bitAnd(64) != 0
  }

  /** Holds if this method is abstract. */
  predicate isAbstract() {
    // Abstract is 0x0400
    this.getAccessFlags().bitAnd(1024) != 0
  }

  Instruction getAnInstruction() { il_instruction_method(result, this) }

  Instruction getInstruction(int i) { il_instruction_parent(result, i, this) }

  /** Gets the local variable at the given index in this method. */
  Variable getVariable(int i) {
    result.getMethod() = this and
    result.getIndex() = i
  }

  string getFullyQualifiedName() {
    result = this.getDeclaringType().getFullName() + "." + this.getName()
  }

  Parameter getParameter(int i) {
    result.getMethod() = this and
    result.getIndex() = i
  }

  /** Gets the parenthesized parameter type signature, e.g. `(System.String,System.Int32)`. */
  string getParamSignature() { il_method_param_signature(this, result) }

  Type getDeclaringType() { methods(this, _, _, result) }

  Location getLocation() { none() } // TODO: Extract
}

pragma[nomagic]
private predicate hasMethodAndOffset(Method m, int offset, Instruction instr) {
  instr.getEnclosingMethod() = m and
  instr.getOffset() = offset
}

pragma[nomagic]
private predicate hasMethodAndIndex(Method m, int index, Instruction instr) {
  m.getInstruction(index) = instr
}

private predicate isBackEdge(Instruction instr1, Instruction instr2) {
  exists(Method m, int index1, int index2 |
    m.getInstruction(index1) = instr1 and
    m.getInstruction(index2) = instr2 and
    instr1.getASuccessor() = instr2 and
    index2 < index1
  )
}

class Instruction extends @il_instruction {
  string toString() {
    exists(string s |
      instruction_string(this, s) and
      result = s + " (" + this.getEnclosingMethod() + ": " + this.getOffset() + ")"
    )
  }

  Location getLocation() { instruction_location(this, result.getRawLocation()) }

  Method getEnclosingMethod() { result.getAnInstruction() = this }

  int getOffset() { il_instruction(this, result, _) }

  Instruction getAPredecessor() { result.getASuccessor() = this }

  Instruction getABackwardPredecessor() { result.getAForwardSuccessor() = this }

  Instruction getASuccessor() {
    exists(int offset, Method m |
      hasMethodAndIndex(m, offset, this) and
      hasMethodAndIndex(m, offset + 1, result)
    )
  }

  final Instruction getAForwardSuccessor() {
    result = this.getASuccessor() and not isBackEdge(this, result)
  }
}

class Nop extends @il_nop, Instruction { }

class Break extends @il_break, Instruction { }

class Ldarg_0 extends @il_ldarg_0, LoadArgument {
  override int getArgumentIndex() { result = 0 }
}

class Ldarg_1 extends @il_ldarg_1, LoadArgument {
  override int getArgumentIndex() { result = 1 }
}

class Ldarg_2 extends @il_ldarg_2, LoadArgument {
  override int getArgumentIndex() { result = 2 }
}

class Ldarg_3 extends @il_ldarg_3, LoadArgument {
  override int getArgumentIndex() { result = 3 }
}

class Ldloc_0 extends @il_ldloc_0, LoadLocal {
  override int getLocalVariableIndex() { result = 0 }
}

class Ldloc_1 extends @il_ldloc_1, LoadLocal {
  override int getLocalVariableIndex() { result = 1 }
}

class Ldloc_2 extends @il_ldloc_2, LoadLocal {
  override int getLocalVariableIndex() { result = 2 }
}

class Ldloc_3 extends @il_ldloc_3, LoadLocal {
  override int getLocalVariableIndex() { result = 3 }
}

class Stloc_0 extends @il_stloc_0, StoreLocal {
  override int getLocalVariableIndex() { result = 0 }
}

class Stloc_1 extends @il_stloc_1, StoreLocal {
  override int getLocalVariableIndex() { result = 1 }
}

class Stloc_2 extends @il_stloc_2, StoreLocal {
  override int getLocalVariableIndex() { result = 2 }
}

class Stloc_3 extends @il_stloc_3, StoreLocal {
  override int getLocalVariableIndex() { result = 3 }
}

abstract class LoadArgument extends Instruction {
  abstract int getArgumentIndex();
}

class Ldarg_S extends @il_ldarg_S, LoadArgument {
  override int getArgumentIndex() { il_operand_byte(this, result) }
}

class Ldarga_S extends @il_ldarga_S, Instruction { }

abstract class StoreArgument extends Instruction { }

class Starg_S extends @il_starg_S, StoreArgument { }

class Ldloc_S extends @il_ldloc_S, LoadLocal {
  override int getLocalVariableIndex() { il_operand_local_index(this, result) }
}

abstract class LoadLocal extends Instruction {
  abstract int getLocalVariableIndex();

  /** Gets the local variable that this instruction loads. */
  Variable getLocalVariable() {
    result = this.getEnclosingMethod().getVariable(this.getLocalVariableIndex())
  }
}

abstract class LoadAddressOfLocal extends Instruction {
  /** Gets the local variable index. */
  int getLocalVariableIndex() { il_operand_local_index(this, result) }

  /** Gets the local variable whose address this instruction loads. */
  Variable getLocalVariable() {
    result = this.getEnclosingMethod().getVariable(this.getLocalVariableIndex())
  }
}

class Ldloca_S extends @il_ldloca_S, LoadAddressOfLocal { }

class Stloc_S extends @il_stloc_S, StoreLocal {
  override int getLocalVariableIndex() { il_operand_local_index(this, result) }
}

class Ldnull extends @il_ldnull, Instruction { }

/** An instruction that loads a constant onto the evaluation stack. */
abstract class LoadConstant extends Instruction {
  abstract string getValue();

  abstract int getSize();
}

class Ldc_I4_M1 extends @il_ldc_I4_M1, LoadConstant {
  final override string getValue() { result = "-1" }

  final override int getSize() { result = 4 } // int32
}

class Ldc_I4_0 extends @il_ldc_I4_0, LoadConstant {
  final override string getValue() { result = "0" }

  final override int getSize() { result = 4 } // int32
}

class Ldc_I4_1 extends @il_ldc_I4_1, LoadConstant {
  final override string getValue() { result = "1" }

  final override int getSize() { result = 4 } // int32
}

class Ldc_I4_2 extends @il_ldc_I4_2, LoadConstant {
  final override string getValue() { result = "2" }

  final override int getSize() { result = 4 } // int32
}

class Ldc_I4_3 extends @il_ldc_I4_3, LoadConstant {
  final override string getValue() { result = "3" }

  final override int getSize() { result = 4 } // int32
}

class Ldc_I4_4 extends @il_ldc_I4_4, LoadConstant {
  final override string getValue() { result = "4" }

  final override int getSize() { result = 4 } // int32
}

class Ldc_I4_5 extends @il_ldc_I4_5, LoadConstant {
  final override string getValue() { result = "5" }

  final override int getSize() { result = 4 } // int32
}

class Ldc_I4_6 extends @il_ldc_I4_6, LoadConstant {
  final override string getValue() { result = "6" }

  final override int getSize() { result = 4 } // int32
}

class Ldc_I4_7 extends @il_ldc_I4_7, LoadConstant {
  final override string getValue() { result = "7" }

  final override int getSize() { result = 4 } // int32
}

class Ldc_I4_8 extends @il_ldc_I4_8, LoadConstant {
  final override string getValue() { result = "8" }

  final override int getSize() { result = 4 } // int32
}

class Ldc_I4_S extends @il_ldc_I4_S, LoadConstant {
  final override string getValue() {
    exists(int k |
      il_operand_sbyte(this, k) and
      result = k.toString()
    )
  }

  final override int getSize() { result = 1 } // int8
}

class Ldc_I4 extends @il_ldc_I4, LoadConstant {
  final override string getValue() {
    exists(int k |
      il_operand_int(this, k) and
      result = k.toString()
    )
  }

  final override int getSize() { result = 4 } // int32
}

class Ldc_I8 extends @il_ldc_I8, LoadConstant {
  final override string getValue() {
    exists(int k |
      // NOTE: QL does not have 64-bit integers. This should be a big-int
      il_operand_int(this, k) and
      result = k.toString()
    )
  }

  final override int getSize() { result = 8 } // int64
}

class Ldc_R4 extends @il_ldc_R4, LoadConstant {
  final override string getValue() {
    exists(float f |
      il_operand_float(this, f) and
      result = f.toString()
    )
  }

  /** Gets the float value loaded by this instruction. */
  float getFloatValue() { il_operand_float(this, result) }

  final override int getSize() { result = 4 } // float32
}

class Ldc_R8 extends @il_ldc_R8, LoadConstant {
  final override string getValue() {
    exists(float d |
      il_operand_double(this, d) and
      result = d.toString()
    )
  }

  /** Gets the double value loaded by this instruction. */
  float getDoubleValue() { il_operand_double(this, result) }

  final override int getSize() { result = 8 } // float64
}

class Dup extends @il_dup, Instruction { }

class Il_pop extends @il_il_pop, Instruction { }

abstract class CallOrNewObject extends Instruction {
  final int getNumberOfArguments() { il_number_of_arguments(this, result) }

  final string getExternalName() { il_call_target_unresolved(this, result) }

  /** Gets the parenthesized parameter type signature, e.g. `(System.String,System.Int32)`. */
  final string getParamSignature() { il_call_target_param_signature(this, result) }
}

abstract class Call extends CallOrNewObject {
  final predicate hasReturnValue() { il_call_has_return_value(this) }

  Method getTarget() { result.getFullyQualifiedName() = this.getExternalName() }
}

class Il_jmp extends @il_il_jmp, Call { }

class Il_call extends @il_il_call, Call { }

class Calli extends @il_calli, Call { }

class Il_ret extends @il_il_ret, Instruction { }

abstract class BranchInstruction extends Instruction {
  abstract predicate isUnconditionalJump();

  final override Instruction getASuccessor() {
    not this.isUnconditionalJump() and
    result = super.getASuccessor()
    or
    result = this.getABranchTarget()
  }

  Instruction getABranchTarget() {
    exists(Method m, int delta |
      il_branch_target(this, delta) and
      this.getEnclosingMethod() = m and
      hasMethodAndOffset(m, delta, result)
    )
  }

  Instruction getFallThrough() {
    not this.isUnconditionalJump() and
    result = super.getASuccessor() and
    result != this.getABranchTarget()
  }
}

abstract class UnconditionalBranchInstruction extends BranchInstruction {
  final override predicate isUnconditionalJump() { any() }
}

class Br_S extends @il_br_S, UnconditionalBranchInstruction { }

abstract class BooleanBranchInstruction extends BranchInstruction {
  final override predicate isUnconditionalJump() { none() }
}

abstract class BooleanBranchFalse extends BooleanBranchInstruction { }

class Brfalse_S extends @il_brfalse_S, BooleanBranchFalse { }

abstract class BooleanBranchTrue extends BooleanBranchInstruction { }

class Brtrue_S extends @il_brtrue_S, BooleanBranchTrue { }

abstract class RelationalBranchInstruction extends BranchInstruction {
  final override predicate isUnconditionalJump() { none() }
}

class Beq_S extends @il_beq_S, RelationalBranchInstruction { }

class Bge_S extends @il_bge_S, RelationalBranchInstruction { }

class Bgt_S extends @il_bgt_S, RelationalBranchInstruction { }

class Ble_S extends @il_ble_S, RelationalBranchInstruction { }

class Blt_S extends @il_blt_S, RelationalBranchInstruction { }

class Bne_un_S extends @il_bne_un_S, RelationalBranchInstruction { }

class Bge_un_S extends @il_bge_un_S, RelationalBranchInstruction { }

class Bgt_un_S extends @il_bgt_un_S, RelationalBranchInstruction { }

class Ble_un_S extends @il_ble_un_S, RelationalBranchInstruction { }

class Blt_un_S extends @il_blt_un_S, RelationalBranchInstruction { }

class Br extends @il_br, UnconditionalBranchInstruction { }

class Brfalse extends @il_brfalse, BooleanBranchFalse { }

class Brtrue extends @il_brtrue, BooleanBranchTrue { }

class Beq extends @il_beq, RelationalBranchInstruction { }

class Bge extends @il_bge, RelationalBranchInstruction { }

class Bgt extends @il_bgt, RelationalBranchInstruction { }

class Ble extends @il_ble, RelationalBranchInstruction { }

class Blt extends @il_blt, RelationalBranchInstruction { }

class Bne_un extends @il_bne_un, RelationalBranchInstruction { }

class Bge_un extends @il_bge_un, RelationalBranchInstruction { }

class Bgt_un extends @il_bgt_un, RelationalBranchInstruction { }

class Ble_un extends @il_ble_un, RelationalBranchInstruction { }

class Blt_un extends @il_blt_un, RelationalBranchInstruction { }

class Switch extends @il_switch, Instruction { }

/** An instruction that loads a value indirectly through a pointer. */
abstract class LoadIndirectInstruction extends Instruction { }

class Ldind_I1 extends @il_ldind_I1, LoadIndirectInstruction { }

class Ldind_U1 extends @il_ldind_U1, LoadIndirectInstruction { }

class Ldind_I2 extends @il_ldind_I2, LoadIndirectInstruction { }

class Ldind_U2 extends @il_ldind_U2, LoadIndirectInstruction { }

class Ldind_I4 extends @il_ldind_I4, LoadIndirectInstruction { }

class Ldind_U4 extends @il_ldind_U4, LoadIndirectInstruction { }

class Ldind_I8 extends @il_ldind_I8, LoadIndirectInstruction { }

class Ldind_I extends @il_ldind_I, LoadIndirectInstruction { }

class Ldind_R4 extends @il_ldind_R4, LoadIndirectInstruction { }

class Ldind_R8 extends @il_ldind_R8, LoadIndirectInstruction { }

class Ldind_Ref extends @il_ldind_Ref, LoadIndirectInstruction { }

/** An instruction that stores a value indirectly through a pointer. */
abstract class StoreIndirectInstruction extends Instruction { }

class Stind_Ref extends @il_stind_Ref, StoreIndirectInstruction { }

class Stind_I1 extends @il_stind_I1, StoreIndirectInstruction { }

class Stind_I2 extends @il_stind_I2, StoreIndirectInstruction { }

class Stind_I4 extends @il_stind_I4, StoreIndirectInstruction { }

class Stind_I8 extends @il_stind_I8, StoreIndirectInstruction { }

class Stind_R4 extends @il_stind_R4, StoreIndirectInstruction { }

class Stind_R8 extends @il_stind_R8, StoreIndirectInstruction { }

abstract class BinaryInstruction extends Instruction { }

abstract class ArithmeticInstruction extends BinaryInstruction { }

abstract class AddInstruction extends ArithmeticInstruction { }

class Add extends @il_add, AddInstruction { }

abstract class SubInstruction extends ArithmeticInstruction { }

class Sub extends @il_sub, SubInstruction { }

abstract class MulInstruction extends ArithmeticInstruction { }

class Mul extends @il_mul, MulInstruction { }

abstract class DivInstruction extends ArithmeticInstruction { }

class Div extends @il_div, DivInstruction { }

class Div_un extends @il_div_un, DivInstruction { }

// TODO: Support rem in the IR
class Rem extends @il_rem, ArithmeticInstruction { }

class Rem_un extends @il_rem_un, ArithmeticInstruction { }

abstract class BitwiseInstruction extends BinaryInstruction { }

class And extends @il_and, BitwiseInstruction { }

class Or extends @il_or, BitwiseInstruction { }

class Xor extends @il_xor, BitwiseInstruction { }

class Shl extends @il_shl, BitwiseInstruction { }

class Shr extends @il_shr, BitwiseInstruction { }

class Shr_un extends @il_shr_un, BitwiseInstruction { }

abstract class UnaryInstruction extends Instruction { }

class Neg extends @il_neg, UnaryInstruction { }

class Not extends @il_not, UnaryInstruction { }

/** An instruction that converts a value from one type to another. */
abstract class ConversionInstruction extends UnaryInstruction { }

class Conv_I1 extends @il_conv_I1, ConversionInstruction { }

class Conv_I2 extends @il_conv_I2, ConversionInstruction { }

class Conv_I4 extends @il_conv_I4, ConversionInstruction { }

class Conv_I8 extends @il_conv_I8, ConversionInstruction { }

class Conv_R4 extends @il_conv_R4, ConversionInstruction { }

class Conv_R8 extends @il_conv_R8, ConversionInstruction { }

class Conv_U4 extends @il_conv_U4, ConversionInstruction { }

class Conv_U8 extends @il_conv_U8, ConversionInstruction { }

class Callvirt extends @il_callvirt, Call { }

class Cpobj extends @il_cpobj, Instruction { }

class Ldobj extends @il_ldobj, Instruction { }

class Ldstr extends @il_ldstr, Instruction {
  string getValue() { il_operand_string(this, result) }
}

class Newobj extends @il_newobj, CallOrNewObject {
  /** ... If it exists. */
  Method getConstructor() { result.getFullyQualifiedName() = this.getExternalName() }
}

class Castclass extends @il_castclass, Instruction { }

class Isinst extends @il_isinst, Instruction { }

class Conv_R_Un extends @il_conv_R_Un, ConversionInstruction { }

class Unbox extends @il_unbox, Instruction { }

class Throw extends @il_throw, Instruction { }

/** An instruction that loads a field value. */
abstract class LoadFieldInstruction extends Instruction {
  Field getField() {
    exists(string declaringTypeName, string fieldName |
      il_field_operand(this, declaringTypeName, fieldName) and
      fieldHasDeclaringTypeNameAndName(declaringTypeName, fieldName, result)
    )
  }

  predicate isStatic() { none() }

  predicate onlyComputesAddress() { none() }
}

/** An instruction that loads an instance field value. */
class Ldfld extends @il_ldfld, LoadFieldInstruction { }

/** An instruction that loads the address of an instance field. */
class Ldflda extends @il_ldflda, LoadFieldInstruction {
  final override predicate onlyComputesAddress() { any() }
}

/** An instruction that loads a static field value. */
class Ldsfld extends @il_ldsfld, LoadFieldInstruction {
  final override predicate isStatic() { any() }
}

/** An instruction that loads the address of a static field. */
class Ldsflda extends @il_ldsflda, LoadFieldInstruction {
  final override predicate isStatic() { any() }

  final override predicate onlyComputesAddress() { any() }
}

pragma[nomagic]
private predicate fieldHasDeclaringTypeNameAndName(
  string declaringTypeName, string fieldName, Field f
) {
  f.getDeclaringType().getFullName() = declaringTypeName and
  f.getName() = fieldName
}

/** An instruction that stores a value to a field. */
abstract class StoreFieldInstruction extends Instruction {
  Field getField() {
    exists(string declaringTypeName, string fieldName |
      il_field_operand(this, declaringTypeName, fieldName) and
      fieldHasDeclaringTypeNameAndName(declaringTypeName, fieldName, result)
    )
  }

  predicate isStatic() { none() }
}

/** An instruction that stores a value to an instance field. */
class Stfld extends @il_stfld, StoreFieldInstruction { }

/** An instruction that stores a value to a static field. */
class Stsfld extends @il_stsfld, StoreFieldInstruction {
  final override predicate isStatic() { any() }
}

class Stobj extends @il_stobj, Instruction { }

class Conv_ovf_I1_Un extends @il_conv_ovf_I1_Un, ConversionInstruction { }

class Conv_ovf_I2_Un extends @il_conv_ovf_I2_Un, ConversionInstruction { }

class Conv_ovf_I4_Un extends @il_conv_ovf_I4_Un, ConversionInstruction { }

class Conv_ovf_I8_Un extends @il_conv_ovf_I8_Un, ConversionInstruction { }

class Conv_ovf_U1_Un extends @il_conv_ovf_U1_Un, ConversionInstruction { }

class Conv_ovf_U2_Un extends @il_conv_ovf_U2_Un, ConversionInstruction { }

class Conv_ovf_U4_Un extends @il_conv_ovf_U4_Un, ConversionInstruction { }

class Conv_ovf_U8_Un extends @il_conv_ovf_U8_Un, ConversionInstruction { }

class Conv_ovf_I_Un extends @il_conv_ovf_I_Un, ConversionInstruction { }

class Conv_ovf_U_Un extends @il_conv_ovf_U_Un, ConversionInstruction { }

class Box extends @il_box, Instruction { }

class Newarr extends @il_newarr, Instruction { }

class Ldlen extends @il_ldlen, Instruction { }

class Ldelema extends @il_ldelema, Instruction { }

/** An instruction that loads an element from an array. */
abstract class LoadElementInstruction extends Instruction { }

class Ldelem_I1 extends @il_ldelem_I1, LoadElementInstruction { }

class Ldelem_U1 extends @il_ldelem_U1, LoadElementInstruction { }

class Ldelem_I2 extends @il_ldelem_I2, LoadElementInstruction { }

class Ldelem_U2 extends @il_ldelem_U2, LoadElementInstruction { }

class Ldelem_I4 extends @il_ldelem_I4, LoadElementInstruction { }

class Ldelem_U4 extends @il_ldelem_U4, LoadElementInstruction { }

class Ldelem_I8 extends @il_ldelem_I8, LoadElementInstruction { }

class Ldelem_I extends @il_ldelem_I, LoadElementInstruction { }

class Ldelem_R4 extends @il_ldelem_R4, LoadElementInstruction { }

class Ldelem_R8 extends @il_ldelem_R8, LoadElementInstruction { }

class Ldelem_Ref extends @il_ldelem_Ref, LoadElementInstruction { }

/** An instruction that stores an element to an array. */
abstract class StoreElementInstruction extends Instruction { }

class Stelem_I extends @il_stelem_I, StoreElementInstruction { }

class Stelem_I1 extends @il_stelem_I1, StoreElementInstruction { }

class Stelem_I2 extends @il_stelem_I2, StoreElementInstruction { }

class Stelem_I4 extends @il_stelem_I4, StoreElementInstruction { }

class Stelem_I8 extends @il_stelem_I8, StoreElementInstruction { }

class Stelem_R4 extends @il_stelem_R4, StoreElementInstruction { }

class Stelem_R8 extends @il_stelem_R8, StoreElementInstruction { }

class Stelem_Ref extends @il_stelem_Ref, StoreElementInstruction { }

class Ldelem extends @il_ldelem, LoadElementInstruction { }

class Stelem extends @il_stelem, StoreElementInstruction { }

class Unbox_any extends @il_unbox_any, Instruction { }

class Conv_ovf_I1 extends @il_conv_ovf_I1, ConversionInstruction { }

class Conv_ovf_U1 extends @il_conv_ovf_U1, ConversionInstruction { }

class Conv_ovf_I2 extends @il_conv_ovf_I2, ConversionInstruction { }

class Conv_ovf_U2 extends @il_conv_ovf_U2, ConversionInstruction { }

class Conv_ovf_I4 extends @il_conv_ovf_I4, ConversionInstruction { }

class Conv_ovf_U4 extends @il_conv_ovf_U4, ConversionInstruction { }

class Conv_ovf_I8 extends @il_conv_ovf_I8, ConversionInstruction { }

class Conv_ovf_U8 extends @il_conv_ovf_U8, ConversionInstruction { }

class Refanyval extends @il_refanyval, Instruction { }

class Ckfinite extends @il_ckfinite, Instruction { }

class Mkrefany extends @il_mkrefany, Instruction { }

class Ldtoken extends @il_ldtoken, Instruction { }

class Conv_U2 extends @il_conv_U2, ConversionInstruction { }

class Conv_U1 extends @il_conv_U1, ConversionInstruction { }

class Conv_I extends @il_conv_I, ConversionInstruction { }

class Conv_ovf_I extends @il_conv_ovf_I, ConversionInstruction { }

class Conv_ovf_U extends @il_conv_ovf_U, ConversionInstruction { }

class Add_ovf extends @il_add_ovf, AddInstruction { }

class Add_ovf_un extends @il_add_ovf_un, AddInstruction { }

class Mul_ovf extends @il_mul_ovf, MulInstruction { }

class Mul_ovf_un extends @il_mul_ovf_un, MulInstruction { }

class Sub_ovf extends @il_sub_ovf, SubInstruction { }

class Sub_ovf_un extends @il_sub_ovf_un, SubInstruction { }

class Endfinally extends @il_endfinally, Instruction { }

class Leave extends @il_leave, Instruction { }

class Leave_s extends @il_leave_s, Instruction { }

class Stind_i extends @il_stind_i, StoreIndirectInstruction { }

class Conv_U extends @il_conv_U, ConversionInstruction { }

class Prefix7 extends @il_prefix7, Instruction { }

class Prefix6 extends @il_prefix6, Instruction { }

class Prefix5 extends @il_prefix5, Instruction { }

class Prefix4 extends @il_prefix4, Instruction { }

class Prefix3 extends @il_prefix3, Instruction { }

class Prefix2 extends @il_prefix2, Instruction { }

class Prefix1 extends @il_prefix1, Instruction { }

class Prefixref extends @il_prefixref, Instruction { }

class Arglist extends @il_arglist, Instruction { }

abstract class RelationalInstruction extends BinaryInstruction { }

class Ceq extends @il_ceq, RelationalInstruction { }

class Cgt extends @il_cgt, RelationalInstruction { }

class Cgt_un extends @il_cgt_un, RelationalInstruction { }

class Clt extends @il_clt, RelationalInstruction { }

class Clt_un extends @il_clt_un, RelationalInstruction { }

class Ldftn extends @il_ldftn, Instruction { }

class Ldvirtftn extends @il_ldvirtftn, Instruction { }

class Ldarg extends @il_ldarg, LoadArgument {
  override int getArgumentIndex() { il_operand_int(this, result) }
}

class Ldarga extends @il_ldarga, Instruction { }

class Starg extends @il_starg, Instruction { }

class Ldloc extends @il_ldloc, LoadLocal {
  override int getLocalVariableIndex() { il_operand_local_index(this, result) }
}

class Ldloca extends @il_ldloca, LoadAddressOfLocal { }

abstract class StoreLocal extends Instruction {
  abstract int getLocalVariableIndex();

  Variable getLocalVariable() {
    result = this.getEnclosingMethod().getVariable(this.getLocalVariableIndex())
  }
}

class Stloc extends @il_stloc, StoreLocal {
  override int getLocalVariableIndex() { il_operand_local_index(this, result) }
}

class Localloc extends @il_localloc, Instruction { }

class Endfilter extends @il_endfilter, Instruction { }

class Unaligned extends @il_unaligned, Instruction { }

class Volatile extends @il_volatile, Instruction { }

class Tail extends @il_tail, Instruction { }

class Initobj extends @il_initobj, Instruction { }

class Constrained extends @il_constrained, Instruction { }

class Cpblk extends @il_cpblk, Instruction { }

class Initblk extends @il_initblk, Instruction { }

class Rethrow extends @il_rethrow, Instruction { }

class Sizeof extends @il_sizeof, Instruction { }

class Refanytype extends @il_refanytype, Instruction { }

class Readonly extends @il_readonly, Instruction { }

private class InstructionElement extends Element, @il_instruction {
  final string toString() { instruction_string(this, result) }
}

private class ParameterElement extends Element, @il_parameter {
  final string toString() { il_parameter(this, _, _, result) }
}
