private import binary

/**
 * A JVM field.
 */
class Field extends @field {
  string toString() { result = this.getName() }

  string getName() { fields(this, result, _) }

  Type getDeclaringType() { fields(this, _, result) }

  Location getLocation() { none() }
}

/**
 * A JVM type (class, interface, enum, etc.).
 */
class Type extends @type {
  string toString() { result = this.getName() }

  /** Gets the full name of this type (e.g., "java.lang.String"). */
  string getFullName() { types(this, result, _, _) }

  /** Gets the package name of this type (e.g., "java.lang"). */
  string getPackage() { types(this, _, result, _) }

  /** Gets the simple name of this type (e.g., "String"). */
  string getName() { types(this, _, _, result) }

  /** Gets a method declared in this type. */
  Method getAMethod() { result.getDeclaringType() = this }

  /** Gets a field declared by this type. */
  Field getAField() { result.getDeclaringType() = this }

  Location getLocation() { none() }
}

/**
 * A JVM method parameter.
 */
class Parameter instanceof @jvm_parameter {
  string toString() { result = this.getName() }

  Method getMethod() { jvm_parameter(this, result, _, _, _) }

  int getSlotIndex() { jvm_parameter(this, _, result, _, _) }

  string getName() { jvm_parameter(this, _, _, result, _) }

  string getDescriptor() { jvm_parameter(this, _, _, _, result) }

  Location getLocation() { none() }
}

/**
 * A JVM method.
 */
class Method extends @method {
  string getName() { methods(this, result, _, _) }

  string toString() { result = this.getName() }

  private string getSignature() { methods(this, _, result, _) }

  /** Gets the parenthesized parameter type signature, e.g. `(Object,long,long)`. */
  string getParamSignature() { il_method_param_signature(this, result) }

  predicate isVoid() { this.getSignature().matches("%)V") }

  Instruction getAnInstruction() { jvm_instruction_method(result, this) }

  Instruction getInstruction(int i) { jvm_instruction_parent(result, i, this) }

  string getFullyQualifiedName() {
    result = this.getDeclaringType().getFullName() + "." + this.getName()
  }

  Parameter getParameter(int i) {
    result.getMethod() = this and
    result.getSlotIndex() = i
  }

  Type getDeclaringType() { methods(this, _, _, result) }

  Location getLocation() { none() }

  /** Gets the raw JVM access flags bitmask for this method. */
  int getAccessFlags() { jvm_method_access_flags(this, result) }

  /** Holds if this method is public. */
  predicate isPublic() { this.getAccessFlags().bitAnd(1) != 0 }

  /** Holds if this method is private. */
  predicate isPrivate() { this.getAccessFlags().bitAnd(2) != 0 }

  /** Holds if this method is protected. */
  predicate isProtected() { this.getAccessFlags().bitAnd(4) != 0 }

  /** Holds if this method is static. */
  predicate isStatic() { this.getAccessFlags().bitAnd(8) != 0 }

  /** Holds if this method is final. */
  predicate isFinal() { this.getAccessFlags().bitAnd(16) != 0 }

  /** Holds if this method is synchronized. */
  predicate isSynchronized() { this.getAccessFlags().bitAnd(32) != 0 }

  /** Holds if this method is a bridge method. */
  predicate isBridge() { this.getAccessFlags().bitAnd(64) != 0 }

  /** Holds if this method accepts variable arguments. */
  predicate isVarArgs() { this.getAccessFlags().bitAnd(128) != 0 }

  /** Holds if this method is native. */
  predicate isNative() { this.getAccessFlags().bitAnd(256) != 0 }

  /** Holds if this method is abstract. */
  predicate isAbstract() { this.getAccessFlags().bitAnd(1024) != 0 }

  /** Holds if this method uses strict floating-point. */
  predicate isStrict() { this.getAccessFlags().bitAnd(2048) != 0 }

  /** Holds if this method is synthetic (compiler-generated). */
  predicate isSynthetic() { this.getAccessFlags().bitAnd(4096) != 0 }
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

/**
 * A JVM bytecode instruction.
 */
class Instruction extends @jvm_instruction {
  string toString() { result = this.getMnemonic() + " (offset: " + this.getOffset() + ")" }

  Location getLocation() { none() }

  Method getEnclosingMethod() { result.getAnInstruction() = this }

  int getOffset() { jvm_instruction(this, result, _) }

  int getOpcode() { jvm_instruction(this, _, result) }

  string getMnemonic() { result = opcodeToMnemonic(this.getOpcode()) }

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

/**
 * Converts a JVM opcode number to its mnemonic name.
 */
private string opcodeToMnemonic0(int opcode) {
  opcode = 0 and result = "nop"
  or
  opcode = 1 and result = "aconst_null"
  or
  opcode = 2 and result = "iconst_m1"
  or
  opcode = 3 and result = "iconst_0"
  or
  opcode = 4 and result = "iconst_1"
  or
  opcode = 5 and result = "iconst_2"
  or
  opcode = 6 and result = "iconst_3"
  or
  opcode = 7 and result = "iconst_4"
  or
  opcode = 8 and result = "iconst_5"
  or
  opcode = 9 and result = "lconst_0"
  or
  opcode = 10 and result = "lconst_1"
  or
  opcode = 11 and result = "fconst_0"
  or
  opcode = 12 and result = "fconst_1"
  or
  opcode = 13 and result = "fconst_2"
  or
  opcode = 14 and result = "dconst_0"
  or
  opcode = 15 and result = "dconst_1"
  or
  opcode = 16 and result = "bipush"
  or
  opcode = 17 and result = "sipush"
  or
  opcode = 18 and result = "ldc"
  or
  opcode = 19 and result = "ldc_w"
  or
  opcode = 20 and result = "ldc2_w"
  or
  opcode = 21 and result = "iload"
  or
  opcode = 22 and result = "lload"
  or
  opcode = 23 and result = "fload"
  or
  opcode = 24 and result = "dload"
  or
  opcode = 25 and result = "aload"
  or
  opcode = 26 and result = "iload_0"
  or
  opcode = 27 and result = "iload_1"
  or
  opcode = 28 and result = "iload_2"
  or
  opcode = 29 and result = "iload_3"
  or
  opcode = 30 and result = "lload_0"
  or
  opcode = 31 and result = "lload_1"
  or
  opcode = 32 and result = "lload_2"
  or
  opcode = 33 and result = "lload_3"
  or
  opcode = 34 and result = "fload_0"
  or
  opcode = 35 and result = "fload_1"
  or
  opcode = 36 and result = "fload_2"
  or
  opcode = 37 and result = "fload_3"
  or
  opcode = 38 and result = "dload_0"
  or
  opcode = 39 and result = "dload_1"
  or
  opcode = 40 and result = "dload_2"
  or
  opcode = 41 and result = "dload_3"
  or
  opcode = 42 and result = "aload_0"
  or
  opcode = 43 and result = "aload_1"
  or
  opcode = 44 and result = "aload_2"
  or
  opcode = 45 and result = "aload_3"
  or
  opcode = 46 and result = "iaload"
  or
  opcode = 47 and result = "laload"
  or
  opcode = 48 and result = "faload"
  or
  opcode = 49 and result = "daload"
  or
  opcode = 50 and result = "aaload"
  or
  opcode = 51 and result = "baload"
  or
  opcode = 52 and result = "caload"
  or
  opcode = 53 and result = "saload"
  or
  opcode = 54 and result = "istore"
  or
  opcode = 55 and result = "lstore"
  or
  opcode = 56 and result = "fstore"
  or
  opcode = 57 and result = "dstore"
  or
  opcode = 58 and result = "astore"
  or
  opcode = 59 and result = "istore_0"
  or
  opcode = 60 and result = "istore_1"
  or
  opcode = 61 and result = "istore_2"
  or
  opcode = 62 and result = "istore_3"
  or
  opcode = 63 and result = "lstore_0"
  or
  opcode = 64 and result = "lstore_1"
  or
  opcode = 65 and result = "lstore_2"
  or
  opcode = 66 and result = "lstore_3"
  or
  opcode = 67 and result = "fstore_0"
  or
  opcode = 68 and result = "fstore_1"
  or
  opcode = 69 and result = "fstore_2"
  or
  opcode = 70 and result = "fstore_3"
  or
  opcode = 71 and result = "dstore_0"
  or
  opcode = 72 and result = "dstore_1"
  or
  opcode = 73 and result = "dstore_2"
  or
  opcode = 74 and result = "dstore_3"
  or
  opcode = 75 and result = "astore_0"
  or
  opcode = 76 and result = "astore_1"
  or
  opcode = 77 and result = "astore_2"
  or
  opcode = 78 and result = "astore_3"
  or
  opcode = 79 and result = "iastore"
  or
  opcode = 80 and result = "lastore"
  or
  opcode = 81 and result = "fastore"
  or
  opcode = 82 and result = "dastore"
  or
  opcode = 83 and result = "aastore"
  or
  opcode = 84 and result = "bastore"
  or
  opcode = 85 and result = "castore"
  or
  opcode = 86 and result = "sastore"
  or
  opcode = 87 and result = "pop"
  or
  opcode = 88 and result = "pop2"
  or
  opcode = 89 and result = "dup"
  or
  opcode = 90 and result = "dup_x1"
  or
  opcode = 91 and result = "dup_x2"
  or
  opcode = 92 and result = "dup2"
  or
  opcode = 93 and result = "dup2_x1"
  or
  opcode = 94 and result = "dup2_x2"
  or
  opcode = 95 and result = "swap"
  or
  opcode = 96 and result = "iadd"
  or
  opcode = 97 and result = "ladd"
  or
  opcode = 98 and result = "fadd"
  or
  opcode = 99 and result = "dadd"
  or
  opcode = 100 and result = "isub"
  or
  opcode = 101 and result = "lsub"
  or
  opcode = 102 and result = "fsub"
  or
  opcode = 103 and result = "dsub"
  or
  opcode = 104 and result = "imul"
  or
  opcode = 105 and result = "lmul"
  or
  opcode = 106 and result = "fmul"
  or
  opcode = 107 and result = "dmul"
  or
  opcode = 108 and result = "idiv"
  or
  opcode = 109 and result = "ldiv"
  or
  opcode = 110 and result = "fdiv"
  or
  opcode = 111 and result = "ddiv"
  or
  opcode = 112 and result = "irem"
  or
  opcode = 113 and result = "lrem"
  or
  opcode = 114 and result = "frem"
  or
  opcode = 115 and result = "drem"
  or
  opcode = 116 and result = "ineg"
  or
  opcode = 117 and result = "lneg"
  or
  opcode = 118 and result = "fneg"
  or
  opcode = 119 and result = "dneg"
  or
  opcode = 120 and result = "ishl"
  or
  opcode = 121 and result = "lshl"
  or
  opcode = 122 and result = "ishr"
  or
  opcode = 123 and result = "lshr"
  or
  opcode = 124 and result = "iushr"
  or
  opcode = 125 and result = "lushr"
  or
  opcode = 126 and result = "iand"
  or
  opcode = 127 and result = "land"
  or
  opcode = 128 and result = "ior"
  or
  opcode = 129 and result = "lor"
  or
  opcode = 130 and result = "ixor"
  or
  opcode = 131 and result = "lxor"
  or
  opcode = 132 and result = "iinc"
  or
  opcode = 133 and result = "i2l"
  or
  opcode = 134 and result = "i2f"
  or
  opcode = 135 and result = "i2d"
  or
  opcode = 136 and result = "l2i"
  or
  opcode = 137 and result = "l2f"
  or
  opcode = 138 and result = "l2d"
  or
  opcode = 139 and result = "f2i"
  or
  opcode = 140 and result = "f2l"
  or
  opcode = 141 and result = "f2d"
  or
  opcode = 142 and result = "d2i"
  or
  opcode = 143 and result = "d2l"
  or
  opcode = 144 and result = "d2f"
  or
  opcode = 145 and result = "i2b"
  or
  opcode = 146 and result = "i2c"
  or
  opcode = 147 and result = "i2s"
  or
  opcode = 148 and result = "lcmp"
  or
  opcode = 149 and result = "fcmpl"
  or
  opcode = 150 and result = "fcmpg"
  or
  opcode = 151 and result = "dcmpl"
  or
  opcode = 152 and result = "dcmpg"
  or
  opcode = 153 and result = "ifeq"
  or
  opcode = 154 and result = "ifne"
  or
  opcode = 155 and result = "iflt"
  or
  opcode = 156 and result = "ifge"
  or
  opcode = 157 and result = "ifgt"
  or
  opcode = 158 and result = "ifle"
  or
  opcode = 159 and result = "if_icmpeq"
  or
  opcode = 160 and result = "if_icmpne"
  or
  opcode = 161 and result = "if_icmplt"
  or
  opcode = 162 and result = "if_icmpge"
  or
  opcode = 163 and result = "if_icmpgt"
  or
  opcode = 164 and result = "if_icmple"
  or
  opcode = 165 and result = "if_acmpeq"
  or
  opcode = 166 and result = "if_acmpne"
  or
  opcode = 167 and result = "goto"
  or
  opcode = 168 and result = "jsr"
  or
  opcode = 169 and result = "ret"
  or
  opcode = 170 and result = "tableswitch"
  or
  opcode = 171 and result = "lookupswitch"
  or
  opcode = 172 and result = "ireturn"
  or
  opcode = 173 and result = "lreturn"
  or
  opcode = 174 and result = "freturn"
  or
  opcode = 175 and result = "dreturn"
  or
  opcode = 176 and result = "areturn"
  or
  opcode = 177 and result = "return"
  or
  opcode = 178 and result = "getstatic"
  or
  opcode = 179 and result = "putstatic"
  or
  opcode = 180 and result = "getfield"
  or
  opcode = 181 and result = "putfield"
  or
  opcode = 182 and result = "invokevirtual"
  or
  opcode = 183 and result = "invokespecial"
  or
  opcode = 184 and result = "invokestatic"
  or
  opcode = 185 and result = "invokeinterface"
  or
  opcode = 186 and result = "invokedynamic"
  or
  opcode = 187 and result = "new"
  or
  opcode = 188 and result = "newarray"
  or
  opcode = 189 and result = "anewarray"
  or
  opcode = 190 and result = "arraylength"
  or
  opcode = 191 and result = "athrow"
  or
  opcode = 192 and result = "checkcast"
  or
  opcode = 193 and result = "instanceof"
  or
  opcode = 194 and result = "monitorenter"
  or
  opcode = 195 and result = "monitorexit"
  or
  opcode = 196 and result = "wide"
  or
  opcode = 197 and result = "multianewarray"
  or
  opcode = 198 and result = "ifnull"
  or
  opcode = 199 and result = "ifnonnull"
  or
  opcode = 200 and result = "goto_w"
  or
  opcode = 201 and result = "jsr_w"
}

bindingset[opcode]
private string opcodeToMnemonic(int opcode) {
  result = opcodeToMnemonic0(opcode)
  or
  not exists(opcodeToMnemonic0(opcode)) and
  result = "unknown_" + opcode.toString()
}

// ============================================================================
// Instruction Categories
// ============================================================================
/** A no-operation instruction. */
class Nop extends @jvm_nop, Instruction { }

/** Pushes null onto the stack. */
class AconstNull extends @jvm_aconst_null, LoadConstant { }

// Load local variable instructions (abstract base classes)
/** An instruction that loads a local variable onto the stack. */
abstract class LoadLocal extends Instruction {
  abstract int getLocalVariableIndex();
}

/** An instruction that stores a value into a local variable. */
abstract class StoreLocal extends Instruction {
  abstract int getLocalVariableIndex();
}

// iload variants
class Iload extends @jvm_iload, LoadLocal {
  override int getLocalVariableIndex() { jvm_operand_local_index(this, result) }
}

class Iload0 extends @jvm_iload_0, LoadLocal {
  override int getLocalVariableIndex() { result = 0 }
}

class Iload1 extends @jvm_iload_1, LoadLocal {
  override int getLocalVariableIndex() { result = 1 }
}

class Iload2 extends @jvm_iload_2, LoadLocal {
  override int getLocalVariableIndex() { result = 2 }
}

class Iload3 extends @jvm_iload_3, LoadLocal {
  override int getLocalVariableIndex() { result = 3 }
}

// lload variants
class Lload extends @jvm_lload, LoadLocal {
  override int getLocalVariableIndex() { jvm_operand_local_index(this, result) }
}

class Lload0 extends @jvm_lload_0, LoadLocal {
  override int getLocalVariableIndex() { result = 0 }
}

class Lload1 extends @jvm_lload_1, LoadLocal {
  override int getLocalVariableIndex() { result = 1 }
}

class Lload2 extends @jvm_lload_2, LoadLocal {
  override int getLocalVariableIndex() { result = 2 }
}

class Lload3 extends @jvm_lload_3, LoadLocal {
  override int getLocalVariableIndex() { result = 3 }
}

// fload variants
class Fload extends @jvm_fload, LoadLocal {
  override int getLocalVariableIndex() { jvm_operand_local_index(this, result) }
}

class Fload0 extends @jvm_fload_0, LoadLocal {
  override int getLocalVariableIndex() { result = 0 }
}

class Fload1 extends @jvm_fload_1, LoadLocal {
  override int getLocalVariableIndex() { result = 1 }
}

class Fload2 extends @jvm_fload_2, LoadLocal {
  override int getLocalVariableIndex() { result = 2 }
}

class Fload3 extends @jvm_fload_3, LoadLocal {
  override int getLocalVariableIndex() { result = 3 }
}

// dload variants
class Dload extends @jvm_dload, LoadLocal {
  override int getLocalVariableIndex() { jvm_operand_local_index(this, result) }
}

class Dload0 extends @jvm_dload_0, LoadLocal {
  override int getLocalVariableIndex() { result = 0 }
}

class Dload1 extends @jvm_dload_1, LoadLocal {
  override int getLocalVariableIndex() { result = 1 }
}

class Dload2 extends @jvm_dload_2, LoadLocal {
  override int getLocalVariableIndex() { result = 2 }
}

class Dload3 extends @jvm_dload_3, LoadLocal {
  override int getLocalVariableIndex() { result = 3 }
}

// aload variants
class Aload extends @jvm_aload, LoadLocal {
  override int getLocalVariableIndex() { jvm_operand_local_index(this, result) }
}

class Aload0 extends @jvm_aload_0, LoadLocal {
  override int getLocalVariableIndex() { result = 0 }
}

class Aload1 extends @jvm_aload_1, LoadLocal {
  override int getLocalVariableIndex() { result = 1 }
}

class Aload2 extends @jvm_aload_2, LoadLocal {
  override int getLocalVariableIndex() { result = 2 }
}

class Aload3 extends @jvm_aload_3, LoadLocal {
  override int getLocalVariableIndex() { result = 3 }
}

// istore variants
class Istore extends @jvm_istore, StoreLocal {
  override int getLocalVariableIndex() { jvm_operand_local_index(this, result) }
}

class Istore0 extends @jvm_istore_0, StoreLocal {
  override int getLocalVariableIndex() { result = 0 }
}

class Istore1 extends @jvm_istore_1, StoreLocal {
  override int getLocalVariableIndex() { result = 1 }
}

class Istore2 extends @jvm_istore_2, StoreLocal {
  override int getLocalVariableIndex() { result = 2 }
}

class Istore3 extends @jvm_istore_3, StoreLocal {
  override int getLocalVariableIndex() { result = 3 }
}

// lstore variants
class Lstore extends @jvm_lstore, StoreLocal {
  override int getLocalVariableIndex() { jvm_operand_local_index(this, result) }
}

class Lstore0 extends @jvm_lstore_0, StoreLocal {
  override int getLocalVariableIndex() { result = 0 }
}

class Lstore1 extends @jvm_lstore_1, StoreLocal {
  override int getLocalVariableIndex() { result = 1 }
}

class Lstore2 extends @jvm_lstore_2, StoreLocal {
  override int getLocalVariableIndex() { result = 2 }
}

class Lstore3 extends @jvm_lstore_3, StoreLocal {
  override int getLocalVariableIndex() { result = 3 }
}

// fstore variants
class Fstore extends @jvm_fstore, StoreLocal {
  override int getLocalVariableIndex() { jvm_operand_local_index(this, result) }
}

class Fstore0 extends @jvm_fstore_0, StoreLocal {
  override int getLocalVariableIndex() { result = 0 }
}

class Fstore1 extends @jvm_fstore_1, StoreLocal {
  override int getLocalVariableIndex() { result = 1 }
}

class Fstore2 extends @jvm_fstore_2, StoreLocal {
  override int getLocalVariableIndex() { result = 2 }
}

class Fstore3 extends @jvm_fstore_3, StoreLocal {
  override int getLocalVariableIndex() { result = 3 }
}

// dstore variants
class Dstore extends @jvm_dstore, StoreLocal {
  override int getLocalVariableIndex() { jvm_operand_local_index(this, result) }
}

class Dstore0 extends @jvm_dstore_0, StoreLocal {
  override int getLocalVariableIndex() { result = 0 }
}

class Dstore1 extends @jvm_dstore_1, StoreLocal {
  override int getLocalVariableIndex() { result = 1 }
}

class Dstore2 extends @jvm_dstore_2, StoreLocal {
  override int getLocalVariableIndex() { result = 2 }
}

class Dstore3 extends @jvm_dstore_3, StoreLocal {
  override int getLocalVariableIndex() { result = 3 }
}

// astore variants
class Astore extends @jvm_astore, StoreLocal {
  override int getLocalVariableIndex() { jvm_operand_local_index(this, result) }
}

class Astore0 extends @jvm_astore_0, StoreLocal {
  override int getLocalVariableIndex() { result = 0 }
}

class Astore1 extends @jvm_astore_1, StoreLocal {
  override int getLocalVariableIndex() { result = 1 }
}

class Astore2 extends @jvm_astore_2, StoreLocal {
  override int getLocalVariableIndex() { result = 2 }
}

class Astore3 extends @jvm_astore_3, StoreLocal {
  override int getLocalVariableIndex() { result = 3 }
}

// Array load instructions (abstract base)
/** An instruction that loads an element from an array onto the stack. */
abstract class ArrayLoad extends Instruction { }

class Iaload extends @jvm_iaload, ArrayLoad { }

class Laload extends @jvm_laload, ArrayLoad { }

class Faload extends @jvm_faload, ArrayLoad { }

class Daload extends @jvm_daload, ArrayLoad { }

class Aaload extends @jvm_aaload, ArrayLoad { }

class Baload extends @jvm_baload, ArrayLoad { }

class Caload extends @jvm_caload, ArrayLoad { }

class Saload extends @jvm_saload, ArrayLoad { }

// Array store instructions (abstract base)
/** An instruction that stores a value into an array element. */
abstract class ArrayStore extends Instruction { }

class Iastore extends @jvm_iastore, ArrayStore { }

class Lastore extends @jvm_lastore, ArrayStore { }

class Fastore extends @jvm_fastore, ArrayStore { }

class Dastore extends @jvm_dastore, ArrayStore { }

class Aastore extends @jvm_aastore, ArrayStore { }

class Bastore extends @jvm_bastore, ArrayStore { }

class Castore extends @jvm_castore, ArrayStore { }

class Sastore extends @jvm_sastore, ArrayStore { }

// Stack manipulation (abstract bases)
/** An instruction that pops values from the stack without using them. */
abstract class PopInstruction extends Instruction { }

/** An instruction that duplicates values on the stack. */
abstract class DupInstruction extends Instruction { }

class Pop extends @jvm_pop, PopInstruction { }

class Pop2 extends @jvm_pop2, PopInstruction { }

class Dup extends @jvm_dup, DupInstruction { }

class DupX1 extends @jvm_dup_x1, DupInstruction { }

class DupX2 extends @jvm_dup_x2, DupInstruction { }

class Dup2 extends @jvm_dup2, DupInstruction { }

class Dup2X1 extends @jvm_dup2_x1, DupInstruction { }

class Dup2X2 extends @jvm_dup2_x2, DupInstruction { }

class Swap extends @jvm_swap, Instruction { }

// Arithmetic (abstract hierarchy)
/** An instruction that performs a binary operation on two stack operands. */
abstract class BinaryInstruction extends Instruction { }

/** An instruction that performs a unary operation on one stack operand. */
abstract class UnaryInstruction extends Instruction { }

/** An arithmetic instruction (add, sub, mul, div, rem). */
abstract class ArithmeticInstruction extends BinaryInstruction { }

/** An addition instruction. */
abstract class AddInstruction extends ArithmeticInstruction { }

/** A subtraction instruction. */
abstract class SubInstruction extends ArithmeticInstruction { }

/** A multiplication instruction. */
abstract class MulInstruction extends ArithmeticInstruction { }

/** A division instruction. */
abstract class DivInstruction extends ArithmeticInstruction { }

/** A remainder instruction. */
abstract class RemInstruction extends ArithmeticInstruction { }

/** A negation instruction. */
abstract class NegInstruction extends UnaryInstruction { }

class Iadd extends @jvm_iadd, AddInstruction { }

class Ladd extends @jvm_ladd, AddInstruction { }

class Fadd extends @jvm_fadd, AddInstruction { }

class Dadd extends @jvm_dadd, AddInstruction { }

class Isub extends @jvm_isub, SubInstruction { }

class Lsub extends @jvm_lsub, SubInstruction { }

class Fsub extends @jvm_fsub, SubInstruction { }

class Dsub extends @jvm_dsub, SubInstruction { }

class Imul extends @jvm_imul, MulInstruction { }

class Lmul extends @jvm_lmul, MulInstruction { }

class Fmul extends @jvm_fmul, MulInstruction { }

class Dmul extends @jvm_dmul, MulInstruction { }

class Idiv extends @jvm_idiv, DivInstruction { }

class Ldiv extends @jvm_ldiv, DivInstruction { }

class Fdiv extends @jvm_fdiv, DivInstruction { }

class Ddiv extends @jvm_ddiv, DivInstruction { }

class Irem extends @jvm_irem, RemInstruction { }

class Lrem extends @jvm_lrem, RemInstruction { }

class Frem extends @jvm_frem, RemInstruction { }

class Drem extends @jvm_drem, RemInstruction { }

class Ineg extends @jvm_ineg, NegInstruction { }

class Lneg extends @jvm_lneg, NegInstruction { }

class Fneg extends @jvm_fneg, NegInstruction { }

class Dneg extends @jvm_dneg, NegInstruction { }

// Shifts and bitwise (abstract hierarchy)
/** A bitwise instruction (and, or, xor). */
abstract class BitwiseInstruction extends BinaryInstruction { }

/** A shift instruction (shl, shr, ushr). */
abstract class ShiftInstruction extends BinaryInstruction { }

class Ishl extends @jvm_ishl, ShiftInstruction { }

class Lshl extends @jvm_lshl, ShiftInstruction { }

class Ishr extends @jvm_ishr, ShiftInstruction { }

class Lshr extends @jvm_lshr, ShiftInstruction { }

class Iushr extends @jvm_iushr, ShiftInstruction { }

class Lushr extends @jvm_lushr, ShiftInstruction { }

class Iand extends @jvm_iand, BitwiseInstruction { }

class Land extends @jvm_land, BitwiseInstruction { }

class Ior extends @jvm_ior, BitwiseInstruction { }

class Lor extends @jvm_lor, BitwiseInstruction { }

class Ixor extends @jvm_ixor, BitwiseInstruction { }

class Lxor extends @jvm_lxor, BitwiseInstruction { }

// iinc
class Iinc extends @jvm_iinc, Instruction {
  int getLocalVariableIndex() { jvm_operand_iinc(this, result, _) }

  int getIncrement() { jvm_operand_iinc(this, _, result) }
}

// Type conversions (abstract hierarchy)
/** An instruction that converts a value from one type to another. */
abstract class ConversionInstruction extends UnaryInstruction { }

class I2l extends @jvm_i2l, ConversionInstruction { }

class I2f extends @jvm_i2f, ConversionInstruction { }

class I2d extends @jvm_i2d, ConversionInstruction { }

class L2i extends @jvm_l2i, ConversionInstruction { }

class L2f extends @jvm_l2f, ConversionInstruction { }

class L2d extends @jvm_l2d, ConversionInstruction { }

class F2i extends @jvm_f2i, ConversionInstruction { }

class F2l extends @jvm_f2l, ConversionInstruction { }

class F2d extends @jvm_f2d, ConversionInstruction { }

class D2i extends @jvm_d2i, ConversionInstruction { }

class D2l extends @jvm_d2l, ConversionInstruction { }

class D2f extends @jvm_d2f, ConversionInstruction { }

class I2b extends @jvm_i2b, ConversionInstruction { }

class I2c extends @jvm_i2c, ConversionInstruction { }

class I2s extends @jvm_i2s, ConversionInstruction { }

// Comparisons (abstract hierarchy)
/** An instruction that compares two values and pushes a result onto the stack. */
abstract class ComparisonInstruction extends BinaryInstruction { }

class Lcmp extends @jvm_lcmp, ComparisonInstruction { }

class Fcmpl extends @jvm_fcmpl, ComparisonInstruction { }

class Fcmpg extends @jvm_fcmpg, ComparisonInstruction { }

class Dcmpl extends @jvm_dcmpl, ComparisonInstruction { }

class Dcmpg extends @jvm_dcmpg, ComparisonInstruction { }

// Branch instructions (abstract hierarchy)
/** A branch instruction that may transfer control to another location. */
abstract class Branch extends Instruction {
  int getBranchTarget() { jvm_branch_target(this, result) }

  /** Gets the instruction at the branch target. */
  Instruction getBranchTargetInstruction() {
    exists(Method m, int target |
      this.getEnclosingMethod() = m and
      target = this.getBranchTarget() and
      hasMethodAndOffset(m, target, result)
    )
  }

  override Instruction getASuccessor() {
    result = Instruction.super.getASuccessor()
    or
    result = this.getBranchTargetInstruction()
  }
}

/** A conditional branch instruction that branches based on a condition. */
abstract class ConditionalBranch extends Branch {
  /** Gets the fall-through successor (when condition is false). */
  Instruction getFallThroughSuccessor() {
    // Fall-through is the next sequential instruction
    exists(int offset, Method m |
      hasMethodAndIndex(m, offset, this) and
      hasMethodAndIndex(m, offset + 1, result)
    )
  }
}

/** A conditional branch that compares a single value against zero or null. */
abstract class UnaryConditionalBranch extends ConditionalBranch { }

/** A conditional branch that compares two values. */
abstract class BinaryConditionalBranch extends ConditionalBranch { }

/** An unconditional branch instruction (goto). */
abstract class UnconditionalBranch extends Branch {
  override Instruction getASuccessor() { result = this.getBranchTargetInstruction() }
}

// Unary conditional branches (compare against zero/null)
class Ifeq extends @jvm_ifeq, UnaryConditionalBranch { }

class Ifne extends @jvm_ifne, UnaryConditionalBranch { }

class Iflt extends @jvm_iflt, UnaryConditionalBranch { }

class Ifge extends @jvm_ifge, UnaryConditionalBranch { }

class Ifgt extends @jvm_ifgt, UnaryConditionalBranch { }

class Ifle extends @jvm_ifle, UnaryConditionalBranch { }

class Ifnull extends @jvm_ifnull, UnaryConditionalBranch { }

class Ifnonnull extends @jvm_ifnonnull, UnaryConditionalBranch { }

// Binary conditional branches (compare two values)
class IfIcmpeq extends @jvm_if_icmpeq, BinaryConditionalBranch { }

class IfIcmpne extends @jvm_if_icmpne, BinaryConditionalBranch { }

class IfIcmplt extends @jvm_if_icmplt, BinaryConditionalBranch { }

class IfIcmpge extends @jvm_if_icmpge, BinaryConditionalBranch { }

class IfIcmpgt extends @jvm_if_icmpgt, BinaryConditionalBranch { }

class IfIcmple extends @jvm_if_icmple, BinaryConditionalBranch { }

class IfAcmpeq extends @jvm_if_acmpeq, BinaryConditionalBranch { }

class IfAcmpne extends @jvm_if_acmpne, BinaryConditionalBranch { }

// Unconditional branches
class Goto extends @jvm_goto, UnconditionalBranch { }

class GotoW extends @jvm_goto_w, UnconditionalBranch { }

class Jsr extends @jvm_jsr, Branch { }

class JsrW extends @jvm_jsr_w, Branch { }

class Ret extends @jvm_ret, Instruction {
  int getLocalVariableIndex() { jvm_operand_local_index(this, result) }
}

// Switch instructions
abstract class Switch extends Instruction {
  int getDefaultTarget() { jvm_switch_default(this, result) }

  override Instruction getASuccessor() {
    exists(Method m, int target |
      this.getEnclosingMethod() = m and
      (
        target = this.getDefaultTarget()
        or
        jvm_switch_case(this, _, _, target)
      ) and
      hasMethodAndOffset(m, target, result)
    )
  }
}

class Tableswitch extends @jvm_tableswitch, Switch { }

class Lookupswitch extends @jvm_lookupswitch, Switch { }

// Return instructions
abstract class Return extends Instruction {
  override Instruction getASuccessor() { none() }
}

class Ireturn extends @jvm_ireturn, Return { }

class Lreturn extends @jvm_lreturn, Return { }

class Freturn extends @jvm_freturn, Return { }

class Dreturn extends @jvm_dreturn, Return { }

class Areturn extends @jvm_areturn, Return { }

class ReturnVoid extends @jvm_return, Return { }

// Field access (abstract hierarchy)
/** An instruction that accesses a field. */
abstract class FieldAccess extends Instruction {
  string getFieldClassName() { jvm_field_operand(this, result, _, _) }

  string getFieldName() { jvm_field_operand(this, _, result, _) }

  string getFieldDescriptor() { jvm_field_operand(this, _, _, result) }

  /** Holds if this is a static field access. */
  predicate isStatic() { this instanceof Getstatic or this instanceof Putstatic }
}

/** An instruction that loads a field value onto the stack. */
abstract class FieldLoad extends FieldAccess { }

/** An instruction that stores a value into a field. */
abstract class FieldStore extends FieldAccess { }

class Getstatic extends @jvm_getstatic, FieldLoad { }

class Putstatic extends @jvm_putstatic, FieldStore { }

class Getfield extends @jvm_getfield, FieldLoad { }

class Putfield extends @jvm_putfield, FieldStore { }

// Method invocations
abstract class Invoke extends Instruction {
  string getCallTarget() { jvm_call_target_unresolved(this, result) }

  string getParamSignature() { jvm_call_target_param_signature(this, result) }

  int getNumberOfArguments() { jvm_number_of_arguments(this, result) }

  predicate hasReturnValue() { jvm_call_has_return_value(this) }
}

class Invokevirtual extends @jvm_invokevirtual, Invoke { }

class Invokespecial extends @jvm_invokespecial, Invoke { }

class Invokestatic extends @jvm_invokestatic, Invoke { }

class Invokeinterface extends @jvm_invokeinterface, Invoke { }

class Invokedynamic extends @jvm_invokedynamic, Instruction { }

// Object creation
class New extends @jvm_new, Instruction {
  string getTypeName() { jvm_type_operand(this, result) }
}

class Newarray extends @jvm_newarray, Instruction { }

class Anewarray extends @jvm_anewarray, Instruction {
  string getElementTypeName() { jvm_type_operand(this, result) }
}

class Multianewarray extends @jvm_multianewarray, Instruction {
  string getTypeName() { jvm_type_operand(this, result) }

  int getDimensions() { jvm_operand_byte(this, result) }
}

class Arraylength extends @jvm_arraylength, Instruction { }

// Exception handling
class Athrow extends @jvm_athrow, Instruction {
  override Instruction getASuccessor() { none() }
}

// Type checking
class Checkcast extends @jvm_checkcast, Instruction {
  string getTypeName() { jvm_type_operand(this, result) }
}

class Instanceof extends @jvm_instanceof, Instruction {
  string getTypeName() { jvm_type_operand(this, result) }
}

// Monitor
class Monitorenter extends @jvm_monitorenter, Instruction { }

class Monitorexit extends @jvm_monitorexit, Instruction { }

// Wide prefix
class Wide extends @jvm_wide, Instruction { }

// Constants (abstract hierarchy)
/** An instruction that loads a constant value onto the stack. */
abstract class LoadConstant extends Instruction { }

/** An instruction that loads an integer constant onto the stack. */
abstract class LoadIntConstant extends LoadConstant {
  /** Gets the integer value loaded by this instruction. */
  abstract int getIntValue();
}

/** An instruction that loads a long constant onto the stack. */
abstract class LoadLongConstant extends LoadConstant {
  /** Gets the long value loaded by this instruction. */
  abstract int getLongValue();
}

/** An instruction that loads a float constant onto the stack. */
abstract class LoadFloatConstant extends LoadConstant {
  /** Gets the float value loaded by this instruction. */
  abstract float getFloatValue();
}

/** An instruction that loads a double constant onto the stack. */
abstract class LoadDoubleConstant extends LoadConstant {
  /** Gets the double value loaded by this instruction. */
  abstract float getDoubleValue();
}

class IconstM1 extends @jvm_iconst_m1, LoadIntConstant {
  override int getIntValue() { result = -1 }
}

class Iconst0 extends @jvm_iconst_0, LoadIntConstant {
  override int getIntValue() { result = 0 }
}

class Iconst1 extends @jvm_iconst_1, LoadIntConstant {
  override int getIntValue() { result = 1 }
}

class Iconst2 extends @jvm_iconst_2, LoadIntConstant {
  override int getIntValue() { result = 2 }
}

class Iconst3 extends @jvm_iconst_3, LoadIntConstant {
  override int getIntValue() { result = 3 }
}

class Iconst4 extends @jvm_iconst_4, LoadIntConstant {
  override int getIntValue() { result = 4 }
}

class Iconst5 extends @jvm_iconst_5, LoadIntConstant {
  override int getIntValue() { result = 5 }
}

class Lconst0 extends @jvm_lconst_0, LoadLongConstant {
  override int getLongValue() { result = 0 }
}

class Lconst1 extends @jvm_lconst_1, LoadLongConstant {
  override int getLongValue() { result = 1 }
}

class Fconst0 extends @jvm_fconst_0, LoadFloatConstant {
  override float getFloatValue() { result = 0.0 }
}

class Fconst1 extends @jvm_fconst_1, LoadFloatConstant {
  override float getFloatValue() { result = 1.0 }
}

class Fconst2 extends @jvm_fconst_2, LoadFloatConstant {
  override float getFloatValue() { result = 2.0 }
}

class Dconst0 extends @jvm_dconst_0, LoadDoubleConstant {
  override float getDoubleValue() { result = 0.0 }
}

class Dconst1 extends @jvm_dconst_1, LoadDoubleConstant {
  override float getDoubleValue() { result = 1.0 }
}

// Push constants (integer values from immediate operand)
class Bipush extends @jvm_bipush, LoadIntConstant {
  override int getIntValue() { jvm_operand_byte(this, result) }
}

class Sipush extends @jvm_sipush, LoadIntConstant {
  override int getIntValue() { jvm_operand_short(this, result) }
}

// Load constants from constant pool
class Ldc extends @jvm_ldc, LoadConstant { }

class LdcW extends @jvm_ldc_w, LoadConstant { }

class Ldc2W extends @jvm_ldc2_w, LoadConstant { }

/**
 * A JVM exception handler entry.
 */
class ExceptionHandler extends @jvm_exception_handler {
  string toString() { result = "exception handler" }

  Method getMethod() { jvm_exception_handler(this, result, _, _, _, _) }

  int getStartPC() { jvm_exception_handler(this, _, result, _, _, _) }

  int getEndPC() { jvm_exception_handler(this, _, _, result, _, _) }

  int getHandlerPC() { jvm_exception_handler(this, _, _, _, result, _) }

  string getCatchType() { jvm_exception_handler(this, _, _, _, _, result) }

  predicate catchesAll() { this.getCatchType() = "" }
}

private class InstructionElement extends Element, @jvm_instruction {
  final string toString() { instruction_string(this, result) }
}

private class ParameterElement extends Element, @jvm_parameter {
  final string toString() { jvm_parameter(this, _, _, result, _) }
}
