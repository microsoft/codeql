private import binary
private import Headers
private import Sections
private import codeql.util.Unit

private class TElement =
  @x86_instruction or @operand or @il_instruction or @method or @il_parameter or @type or
      @jvm_instruction or @jvm_parameter;

class Element extends TElement {
  final string toString() { none() }
}

private class MethodElement extends Element, @method {
  final string toString() { methods(this, result, _, _) }
}

private class TypeElement extends Element, @type {
  final string toString() { types(this, result, _, _) }
}

import internal.Instructions
