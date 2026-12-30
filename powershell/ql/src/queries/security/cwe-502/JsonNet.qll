/**
 * Provides classes and predicates for reasoning about Json.NET (`Newtonsoft.Json`)
 * settings objects that are created and configured in PowerShell.
 */

import powershell
import semmle.code.powershell.dataflow.DataFlow

/** Gets `e` with any surrounding parentheses removed. */
Expr stripParens(Expr e) {
  result = e and not e instanceof ParenExpr
  or
  result = stripParens(e.(ParenExpr).getExpr())
}

/** Gets the literal text of the string expression `e`. */
string getStringText(Expr e) {
  result = e.(StringConstExpr).getValueString()
  or
  result = e.(ExpandableStringExpr).getUnexpandedValue()
}

/**
 * Holds if the lowercase, possibly namespace-qualified, type name `name` refers to the
 * type with the lowercase fully qualified name `qualifiedName`. Unqualified names are
 * accepted since `using namespace` is common in PowerShell scripts.
 */
bindingset[name, qualifiedName]
predicate typeNameMatches(string name, string qualifiedName) {
  name = qualifiedName
  or
  name = qualifiedName.regexpCapture(".*\\.([^.]+)", 1)
}

/** Gets the lowercase, possibly namespace-qualified, name of the type constructed by `oc`. */
string getQualifiedConstructedTypeName(ObjectCreation oc) {
  result = oc.getConstructedTypeExpr().(TypeNameExpr).getPossiblyQualifiedName().toLowerCase()
  or
  result = oc.(DotNetObjectCreation).getLowerCaseConstructedTypeName()
}

/** Holds if `e` is a reference to the static member `member` of the type `qualifiedName`. */
bindingset[qualifiedName]
predicate isStaticMemberOf(Expr e, string qualifiedName, string member) {
  exists(MemberExpr me | me = stripParens(e) |
    me.isStatic() and
    typeNameMatches(me.getQualifier().(TypeNameExpr).getPossiblyQualifiedName().toLowerCase(),
      qualifiedName) and
    member = me.getLowerCaseMemberName()
  )
}

/**
 * Gets the lowercase name of the enum member of the enum type `qualifiedName` that `e`
 * denotes, where `e` is either `[Enum]::Member`, a string such as `'Member'`, or a cast
 * such as `[Enum]'Member'`. Flag combinations such as `'A, B'` yield each member.
 */
bindingset[qualifiedName]
string getEnumMemberName(Expr e, string qualifiedName) {
  isStaticMemberOf(e, qualifiedName, result)
  or
  exists(Expr str |
    str = stripParens(e)
    or
    exists(ConvertExpr cast | cast = stripParens(e) |
      typeNameMatches(cast.getType().getName().toLowerCase(), qualifiedName) and
      str = stripParens(cast.getExpr())
    )
  |
    result = getStringText(str).splitAt(",").trim().toLowerCase()
  )
}

/** Gets the integer value of `e`, if it is an integer constant. */
int getIntValue(Expr e) { result = stripParens(e).getValue().asInt() }

/**
 * A data flow node that creates a Json.NET object, such as a `JsonSerializerSettings`.
 *
 * This includes `New-Object T`, `[T]::new()`, hashtable casts `[T]@{ ... }` and the static
 * factory methods `[JsonSerializer]::Create()` and `[JsonSerializer]::CreateDefault()`.
 */
class JsonNetObjectCreation extends DataFlow::Node {
  string typeName;

  JsonNetObjectCreation() {
    exists(Expr e | e = this.asExpr().getExpr() |
      typeName = getQualifiedConstructedTypeName(e)
      or
      typeName = e.(ConvertExpr).getType().getName().toLowerCase() and
      stripParens(e.(ConvertExpr).getExpr()) instanceof HashTableExpr
      or
      exists(InvokeMemberExpr call | call = e |
        call.isStatic() and
        call.getLowerCaseName() = ["create", "createdefault"] and
        typeNameMatches(call.getQualifier().(TypeNameExpr).getPossiblyQualifiedName().toLowerCase(),
          "newtonsoft.json.jsonserializer") and
        typeName = "newtonsoft.json.jsonserializer"
      )
    )
  }

  /** Holds if this creates an object of the type with the lowercase qualified name `qualifiedName`. */
  bindingset[qualifiedName]
  predicate isOfType(string qualifiedName) { typeNameMatches(typeName, qualifiedName) }

  /** Gets the hashtable used to initialize the properties of the created object, if any. */
  HashTableExpr getInitializer() {
    result = stripParens(this.asExpr().getExpr().(ConvertExpr).getExpr())
    or
    result =
      stripParens(this.asExpr().getExpr().(DotNetObjectCreation).getNamedArgument("property"))
  }

  /**
   * Gets an expression that writes the property `name` (lowercase) of the created object:
   * either a key in the initializer hashtable, or the target of a later assignment
   * `$obj.Name = value`.
   */
  Expr getAPropertyWrite(string name) {
    result = this.getInitializer().getAKey() and
    name = getStringText(result).toLowerCase()
    or
    exists(AssignStmt assign, DataFlow::Node qualifier |
      result = assign.getLeftHandSide() and
      name = result.(MemberExpr).getLowerCaseMemberName() and
      qualifier.asExpr().getExpr() = result.(MemberExpr).getQualifier() and
      DataFlow::localFlow(this, qualifier)
    )
  }

  /** Gets an expression assigned to the property `name` (lowercase) of the created object. */
  Expr getAPropertyValue(string name) { result = getWrittenValue(this.getAPropertyWrite(name)) }
}

/** Gets the value written by the hashtable key or assignment target `write`. */
Expr getWrittenValue(Expr write) {
  result = any(HashTableExpr h).getValueFromKey(write)
  or
  exists(AssignStmt assign |
    assign.getLeftHandSide() = write and result = assign.getRightHandSide()
  )
}

/** Holds if `e` is a `TypeNameHandling` constant other than `None`. */
predicate isUnsafeTypeNameHandlingConstant(Expr e) {
  getEnumMemberName(e, "newtonsoft.json.typenamehandling") = ["objects", "arrays", "all", "auto"]
  or
  getIntValue(e) > 0
}

/** Holds if `e` evaluates to a `TypeNameHandling` value other than `None`. */
predicate isUnsafeTypeNameHandlingValue(Expr e) {
  exists(DataFlow::Node source, DataFlow::Node sink |
    isUnsafeTypeNameHandlingConstant(source.asExpr().getExpr()) and
    sink.asExpr().getExpr() = e and
    DataFlow::localFlow(source, sink)
  )
}

/** A `Newtonsoft.Json.JsonSerializerSettings` or `Newtonsoft.Json.JsonSerializer` creation. */
class JsonSerializerSettingsCreation extends JsonNetObjectCreation {
  JsonSerializerSettingsCreation() {
    this.isOfType(["newtonsoft.json.jsonserializersettings", "newtonsoft.json.jsonserializer"])
  }

  /** Gets an unsafe value assigned to the `TypeNameHandling` property of this object. */
  Expr getAnUnsafeTypeNameHandlingValue() {
    result = this.getAPropertyValue("typenamehandling") and
    isUnsafeTypeNameHandlingValue(result)
  }

  /** Gets a value assigned to the `SerializationBinder` or `Binder` property. */
  Expr getABinderValue() { result = this.getAPropertyValue(["serializationbinder", "binder"]) }

  /**
   * Holds if the `SerializationBinder` or `Binder` property of this object is set to a value
   * other than `$null`. The value need not be resolvable, for example an undefined variable.
   */
  predicate hasBinder() {
    exists(Expr write | write = this.getAPropertyWrite(["serializationbinder", "binder"]) |
      not stripParens(getWrittenValue(write)) instanceof NullLiteral
    )
  }

  /**
   * Holds if this object is created directly as an argument to `JsonConvert.SerializeObject`,
   * so it is only used for serialization.
   */
  predicate isInlineSerializationSettings() {
    exists(InvokeMemberExpr call |
      call.isStatic() and
      call.getLowerCaseName() = "serializeobject" and
      typeNameMatches(call.getQualifier().(TypeNameExpr).getPossiblyQualifiedName().toLowerCase(),
        "newtonsoft.json.jsonconvert") and
      stripParens(call.getAnArgument()) = this.asExpr().getExpr()
    )
  }
}
