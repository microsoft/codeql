/**
 * Provides default sources, sinks and sanitizers for reasoning about
 * path-injection vulnerabilities (uncontrolled data used in a file system path),
 * as well as extension points for adding your own.
 */

private import powershell
private import semmle.code.powershell.dataflow.DataFlow
private import semmle.code.powershell.dataflow.flowsources.FlowSources
private import semmle.code.powershell.Cfg
private import semmle.code.powershell.security.Sanitizers

module PathInjection {
  /**
   * A data flow source for path-injection vulnerabilities.
   */
  abstract class Source extends DataFlow::Node {
    /** Gets a string that describes the type of this flow source. */
    abstract string getSourceType();
  }

  /**
   * A data flow sink for path-injection vulnerabilities. That is, an expression
   * that is used as a file system path.
   */
  abstract class Sink extends DataFlow::Node {
    /** Gets a description of this sink. */
    abstract string getSinkType();

    /**
     * Holds if the file system operation writes, creates, overwrites, moves or
     * deletes the file or directory at this path.
     */
    predicate isWrite() { none() }

    /**
     * Gets a node whose value is written to the file at this path, if the
     * operation writes caller-supplied content.
     */
    DataFlow::Node getADataNode() { none() }
  }

  /**
   * A sanitizer for path-injection vulnerabilities.
   */
  abstract class Sanitizer extends DataFlow::Node { }

  /** A source of remote user input, considered as a flow source for path injection. */
  class RemoteFlowSourceAsSource extends Source {
    RemoteFlowSourceAsSource() { this instanceof RemoteFlowSource }

    override string getSourceType() { result = this.(RemoteFlowSource).getSourceType() }
  }

  /**
   * The `$Request` parameter of an Azure Functions HTTP-triggered PowerShell
   * function (`run.ps1`), whose `Query`, `Body`, `Params` and `Headers`
   * properties are controlled by the HTTP client.
   */
  class AzureFunctionsHttpRequestSource extends Source {
    AzureFunctionsHttpRequestSource() {
      exists(Parameter p |
        p = this.asParameter() and
        p.getFunction() instanceof TopLevelFunction and
        p.matchesName("Request") and
        (
          p.getLocation().getFile().getBaseName().toLowerCase() = "run.ps1"
          or
          exists(CmdCall push |
            push.matchesName("Push-OutputBinding") and
            push.getLocation().getFile() = p.getLocation().getFile()
          )
        )
      )
    }

    override string getSourceType() { result = "Azure Functions HTTP request" }
  }

  /** Gets `e` with any surrounding parentheses removed. */
  private Expr stripParens(Expr e) {
    result = e and not e instanceof ParenExpr
    or
    result = stripParens(e.(ParenExpr).getExpr())
  }

  /** Gets the lowercase literal text of `e`, which may be a string or a `[T]::Member` access. */
  private string getLiteralText(Expr e) {
    result = stripParens(e).(StringConstExpr).getValueString().toLowerCase()
    or
    result = stripParens(e).(MemberExpr).getLowerCaseMemberName()
  }

  /**
   * Holds if `name` is the canonical lowercase name of the cmdlet invoked by
   * `call`, resolving common aliases.
   */
  private predicate cmdletName(CmdCall call, string name) {
    exists(string n | n = call.getLowerCaseName() |
      name = n
      or
      n = ["gc", "cat", "type"] and name = "get-content"
      or
      n = "sc" and name = "set-content"
      or
      n = "ac" and name = "add-content"
      or
      n = "clc" and name = "clear-content"
      or
      n = ["rm", "del", "erase", "rd", "ri", "rmdir"] and name = "remove-item"
      or
      n = ["copy", "cp", "cpi"] and name = "copy-item"
      or
      n = ["move", "mv", "mi"] and name = "move-item"
      or
      n = ["ren", "rni"] and name = "rename-item"
      or
      n = "ni" and name = "new-item"
      or
      n = ["gci", "ls", "dir"] and name = "get-childitem"
      or
      n = "gi" and name = "get-item"
      or
      n = "ipcsv" and name = "import-csv"
      or
      n = "epcsv" and name = "export-csv"
      or
      n = ["iwr", "curl", "wget"] and name = "invoke-webrequest"
      or
      n = "irm" and name = "invoke-restmethod"
    )
  }

  /**
   * Holds if `call` binds the parameter named `param` (lowercase, or one of
   * its aliases `aliases`) to `arg`, either by name or at positional index
   * `pos`. `pos` is the index of the parameter among the positional parameters
   * of the cmdlet; `prior` are the names of the positional parameters that
   * precede it.
   */
  bindingset[param, aliases, pos, prior]
  private Expr getCmdletArgument(CmdCall call, string param, string aliases, int pos, string prior) {
    result = call.getNamedArgument([param, aliases])
    or
    not call.hasNamedArgument([param, aliases]) and
    exists(int boundBefore |
      boundBefore =
        count(string p | p = prior.splitAt(",") and p != "" and call.hasNamedArgument(p)) and
      result = call.getPositionalArgument(pos - boundBefore)
    )
  }

  /** Gets the `-Path`/`-LiteralPath` argument of `call`, or its first positional argument. */
  private Expr getPathArgument(CmdCall call) {
    result = call.getNamedArgument(["path", "literalpath", "lp", "pspath"])
    or
    not call.hasNamedArgument(["path", "literalpath", "lp", "pspath"]) and
    result = call.getPositionalArgument(0)
  }

  /** Gets the pipeline input of `call`, if any. */
  private Expr getPipelineInput(CmdCall call) { result = call.getPipelineArgument() }

  /**
   * Holds if `arg` is used as a file system path by the cmdlet call `call`.
   * `write` indicates whether the operation modifies the file system, and
   * `data` is the content written, if any.
   */
  private predicate cmdletPathArgument(CmdCall call, string name, Expr arg, boolean write, Expr data) {
    cmdletName(call, name) and
    (
      // Cmdlets that read from a path
      name =
        [
          "get-content", "get-childitem", "get-item", "import-csv", "import-clixml",
          "get-itemproperty", "get-filehash", "select-string", "import-powershelldatafile"
        ] and
      arg = getPathArgument(call) and
      write = false and
      data = arg
      or
      // Cmdlets that write caller-supplied content to a path
      name = ["set-content", "add-content"] and
      arg = getPathArgument(call) and
      write = true and
      (
        data = getCmdletArgument(call, "value", "", 1, "path,literalpath,lp,pspath")
        or
        data = getPipelineInput(call)
      )
      or
      name = "out-file" and
      arg = getCmdletArgument(call, "filepath", "literalpath,lp,pspath", 0, "") and
      write = true and
      (
        data = call.getNamedArgument("inputobject")
        or
        data = getPipelineInput(call)
      )
      or
      name = ["export-csv", "export-clixml"] and
      arg = getPathArgument(call) and
      write = true and
      (
        data = call.getNamedArgument("inputobject")
        or
        data = getPipelineInput(call)
      )
      or
      name = "new-item" and
      arg = [getPathArgument(call), call.getNamedArgument("name")] and
      write = true and
      (
        data = call.getNamedArgument("value")
        or
        not call.hasNamedArgument("value") and data = arg
      )
      or
      // Cmdlets that create, overwrite, move or delete the item at a path
      name = ["remove-item", "clear-content", "rename-item", "move-item"] and
      arg = getPathArgument(call) and
      write = true and
      data = arg
      or
      name = ["copy-item", "move-item", "expand-archive", "compress-archive"] and
      arg =
        getCmdletArgument(call, ["destination", "destinationpath"], "", 1,
          "path,literalpath,lp,pspath") and
      write = true and
      data = arg
      or
      name = ["copy-item", "expand-archive"] and
      arg = getPathArgument(call) and
      write = false and
      data = arg
      or
      // The downloaded content is controlled by the remote server
      name = ["invoke-webrequest", "invoke-restmethod"] and
      arg = call.getNamedArgument("outfile") and
      write = true and
      data = arg
      or
      // Uploading an arbitrary local file
      name = ["invoke-webrequest", "invoke-restmethod"] and
      arg = call.getNamedArgument("infile") and
      write = false and
      data = arg
    )
  }

  /** A path argument to a cmdlet that accesses the file system. */
  class CmdletPathSink extends Sink {
    CmdCall call;
    string name;
    boolean write;

    CmdletPathSink() { cmdletPathArgument(call, name, this.asExpr().getExpr(), write, _) }

    override string getSinkType() { result = "call to " + name }

    override predicate isWrite() { write = true }

    override DataFlow::Node getADataNode() {
      exists(Expr data |
        cmdletPathArgument(call, name, this.asExpr().getExpr(), true, data) and
        data != this.asExpr().getExpr() and
        result.asExpr().getExpr() = data
      )
    }
  }

  /**
   * Holds if `ie` is a call to the static method `method` (lowercase) of the
   * .NET type `System.IO.<type>` (lowercase).
   */
  private predicate systemIOStaticCall(InvokeMemberExpr ie, string type, string method) {
    ie.isStatic() and
    method = ie.getLowerCaseName() and
    exists(string qualified |
      qualified = ie.getQualifier().(TypeNameExpr).getPossiblyQualifiedName().toLowerCase() and
      qualified = ["system.io.", "io."] + type
    )
  }

  /** Holds if the `FileMode`/`FileAccess` argument `e` opens a file for writing. */
  private predicate isWriteMode(Expr e) {
    getLiteralText(e) =
      ["create", "createnew", "openorcreate", "append", "truncate", "write", "readwrite"]
  }

  /** Gets a call of a write method on the stream or writer returned by `creation`. */
  private InvokeMemberExpr getAWriteCall(Expr creation) {
    exists(DataFlow::LocalSourceNode src, DataFlow::CallNode write |
      src.asExpr().getExpr() = creation and
      write = src.getAMethodCall() and
      write.getLowerCaseName() =
        ["write", "writeline", "writeasync", "writelineasync", "writebyte", "writeallbytes"] and
      result = write.asExpr().getExpr()
    )
  }

  /**
   * Holds if `arg` is used as a path by the static `System.IO.File`,
   * `System.IO.Directory` or `System.IO.Compression.ZipFile` method call `ie`.
   */
  private predicate dotNetStaticPathArgument(
    InvokeMemberExpr ie, string description, Expr arg, boolean write, Expr data
  ) {
    exists(string type, string method |
      systemIOStaticCall(ie, type, method) and description = type + "." + method
    |
      type = "file" and
      (
        method =
          [
            "readallbytes", "readallbytesasync", "readalllines", "readalllinesasync", "readalltext",
            "readalltextasync", "readlines", "readlinesasync", "openread", "opentext", "openhandle"
          ] and
        arg = ie.getArgument(0) and
        write = false and
        data = arg
        or
        method =
          [
            "writeallbytes", "writeallbytesasync", "writealllines", "writealllinesasync",
            "writealltext", "writealltextasync", "appendalllines", "appendalllinesasync",
            "appendalltext", "appendalltextasync"
          ] and
        arg = ie.getArgument(0) and
        write = true and
        data = ie.getArgument(1)
        or
        method = ["create", "createtext", "appendtext", "openwrite"] and
        arg = ie.getArgument(0) and
        write = true and
        data = [arg, getAWriteCall(ie).getAnArgument()]
        or
        method = "open" and
        arg = ie.getArgument(0) and
        (
          isWriteMode(ie.getArgument([1, 2])) and
          write = true and
          data = [arg, getAWriteCall(ie).getAnArgument()]
          or
          not isWriteMode(ie.getArgument([1, 2])) and
          write = false and
          data = arg
        )
        or
        method = ["delete", "encrypt", "decrypt", "setattributes"] and
        arg = ie.getArgument(0) and
        write = true and
        data = arg
        or
        method = ["copy", "move", "replace", "createsymboliclink"] and
        arg = ie.getArgument(1) and
        write = true and
        data = arg
        or
        method = "copy" and
        arg = ie.getArgument(0) and
        write = false and
        data = arg
        or
        method = ["move", "replace"] and
        arg = ie.getArgument([0, 2]) and
        write = true and
        data = arg
      )
      or
      type = "directory" and
      (
        method =
          [
            "getfiles", "getdirectories", "getfilesystementries", "enumeratefiles",
            "enumeratedirectories", "enumeratefilesystementries"
          ] and
        arg = ie.getArgument(0) and
        write = false and
        data = arg
        or
        method = ["createdirectory", "delete", "createsymboliclink"] and
        arg = ie.getArgument(0) and
        write = true and
        data = arg
        or
        method = "move" and
        arg = ie.getArgument([0, 1]) and
        write = true and
        data = arg
      )
      or
      type = "compression.zipfile" and
      (
        method = ["openread", "open"] and
        arg = ie.getArgument(0) and
        write = false and
        data = arg
        or
        method = "extracttodirectory" and
        arg = ie.getArgument(1) and
        write = true and
        data = arg
        or
        method = "createfromdirectory" and
        arg = ie.getArgument(1) and
        write = true and
        data = arg
      )
    )
  }

  /** A path argument to a static .NET file system method. */
  class DotNetStaticPathSink extends Sink {
    InvokeMemberExpr ie;
    string description;
    boolean write;

    DotNetStaticPathSink() {
      dotNetStaticPathArgument(ie, description, this.asExpr().getExpr(), write, _)
    }

    override string getSinkType() { result = "call to " + description }

    override predicate isWrite() { write = true }

    override DataFlow::Node getADataNode() {
      exists(Expr data |
        dotNetStaticPathArgument(ie, description, this.asExpr().getExpr(), true, data) and
        data != this.asExpr().getExpr() and
        result.asExpr().getExpr() = data
      )
    }
  }

  /** Gets the lowercase name of the type constructed by `oc`, without a `system.` prefix. */
  private string getConstructedTypeName(ObjectCreation oc) {
    exists(string name |
      name = oc.getConstructedTypeExpr().(TypeNameExpr).getPossiblyQualifiedName().toLowerCase()
      or
      name = oc.(DotNetObjectCreation).getLowerCaseConstructedTypeName()
    |
      if name.matches("system.%") then result = name.suffix(7) else result = name
    )
  }

  /** Gets the `i`th constructor argument of the object creation `oc`. */
  private Expr getConstructorArgument(ObjectCreation oc, int i) {
    result = oc.(ConstructorCall).getArgument(i)
    or
    exists(CmdCall newObject, Expr args | newObject = oc |
      (
        args = newObject.getNamedArgument(["argumentlist", "args"])
        or
        not newObject.hasNamedArgument(["argumentlist", "args"]) and
        (
          newObject.hasNamedArgument("typename") and args = newObject.getPositionalArgument(0)
          or
          not newObject.hasNamedArgument("typename") and args = newObject.getPositionalArgument(1)
        )
      ) and
      (
        result = stripParens(args).(ArrayLiteral).getExpr(i)
        or
        not stripParens(args) instanceof ArrayLiteral and
        i = 0 and
        result = stripParens(args)
      )
    )
  }

  /**
   * Holds if `arg` is the path argument of the construction `oc` of a .NET file
   * system type.
   */
  private predicate dotNetConstructorPathArgument(
    ObjectCreation oc, string type, Expr arg, boolean write, Expr data
  ) {
    type = getConstructedTypeName(oc) and
    arg = getConstructorArgument(oc, 0) and
    (
      type = ["io.streamreader", "io.binaryreader"] and
      write = false and
      data = arg
      or
      type = "io.streamwriter" and
      write = true and
      data = [arg, getAWriteCall(oc).getAnArgument()]
      or
      type = "io.filestream" and
      (
        isWriteMode(getConstructorArgument(oc, [1, 2])) and
        write = true and
        data = [arg, getAWriteCall(oc).getAnArgument()]
        or
        not isWriteMode(getConstructorArgument(oc, [1, 2])) and
        write = false and
        data = arg
      )
      or
      type = ["io.fileinfo", "io.directoryinfo"] and
      exists(DataFlow::LocalSourceNode src | src.asExpr().getExpr() = oc |
        // The object is used to modify the file system
        exists(DataFlow::CallNode c | c = src.getAMethodCall() |
          c.getLowerCaseName() =
            [
              "delete", "create", "createtext", "appendtext", "openwrite", "moveto", "copyto",
              "createsubdirectory", "replace", "encrypt", "decrypt"
            ]
        ) and
        write = true and
        data = arg
        or
        not exists(DataFlow::CallNode c | c = src.getAMethodCall() |
          c.getLowerCaseName() =
            [
              "delete", "create", "createtext", "appendtext", "openwrite", "moveto", "copyto",
              "createsubdirectory", "replace", "encrypt", "decrypt"
            ]
        ) and
        write = false and
        data = arg
      )
    )
  }

  /** A path argument to the constructor of a .NET file system type. */
  class DotNetConstructorPathSink extends Sink {
    ObjectCreation oc;
    string type;
    boolean write;

    DotNetConstructorPathSink() {
      dotNetConstructorPathArgument(oc, type, this.asExpr().getExpr(), write, _)
    }

    override string getSinkType() { result = "construction of " + type }

    override predicate isWrite() { write = true }

    override DataFlow::Node getADataNode() {
      exists(Expr data |
        dotNetConstructorPathArgument(oc, type, this.asExpr().getExpr(), true, data) and
        data != this.asExpr().getExpr() and
        result.asExpr().getExpr() = data
      )
    }
  }

  private class ExternalPathInjectionSink extends Sink {
    ExternalPathInjectionSink() { this = ModelOutput::getASinkNode("path-injection").asSink() }

    override string getSinkType() { result = "path injection" }
  }

  /**
   * A call that extracts the file name from a path, such as
   * `[System.IO.Path]::GetFileName($p)` or `Split-Path -Leaf $p`. The result
   * cannot contain directory separators.
   */
  class FileNameSanitizer extends Sanitizer {
    FileNameSanitizer() {
      exists(InvokeMemberExpr ie | ie = this.asExpr().getExpr() |
        systemIOStaticCall(ie, "path", ["getfilename", "getfilenamewithoutextension"])
      )
      or
      exists(SplitPath sp | sp = this.asExpr().getExpr() | sp.isLeaf() or sp.isLeafBaseName())
    }
  }

  /** A parameter with a simple type, such as `[int]`. */
  class TypeSanitizer extends Sanitizer instanceof SimpleTypeSanitizer { }

  /** A parameter that is validated by a `ValidateSet` or `ValidatePattern` attribute. */
  class ValidateAttributeSanitizer extends Sanitizer {
    ValidateAttributeSanitizer() {
      exists(Parameter p |
        p.getAnAttribute().(Attribute).getAName() = ["ValidateSet", "ValidatePattern"] and
        this.asParameter() = p
      )
    }
  }

  /** Holds if `v` is assigned the result of `[System.IO.Path]::GetFullPath(...)`. */
  private predicate isNormalizedPath(Variable v) {
    exists(AssignStmt assign, InvokeMemberExpr ie |
      assign.getLeftHandSide() = v.getAnAccess() and
      ie = stripParens(assign.getRightHandSide()) and
      systemIOStaticCall(ie, "path", "getfullpath")
    )
  }

  /**
   * Holds if the condition `cond` validates the variable `v` as a safe path
   * when it evaluates to `branch`.
   */
  private predicate pathCheck(Expr cond, Variable v, boolean branch) {
    // `$p.StartsWith($root)` after `$p = [System.IO.Path]::GetFullPath(...)`
    exists(InvokeMemberExpr ie | ie = cond |
      ie.matchesName("StartsWith") and
      ie.getQualifier() = v.getAnAccess() and
      isNormalizedPath(v) and
      branch = true
      or
      // `$p.Contains('..')`
      ie.matchesName("Contains") and
      ie.getQualifier() = v.getAnAccess() and
      getLiteralText(ie.getArgument(0)).matches("%..%") and
      branch = false
    )
    or
    // `$p -notmatch '\.\.'` / `$p -match '\.\.'` / `$p -notlike '*..*'` / `$p -like '*..*'`
    exists(BinaryExpr be | be = cond |
      be.getLeft() = v.getAnAccess() and
      getLiteralText(be.getRight()).matches(["%..%", "%\\.\\.%"]) and
      (
        (be instanceof NotMatchExpr or be instanceof NotLikeExpr) and
        branch = true
        or
        (be instanceof MatchExpr or be instanceof LikeExpr) and
        branch = false
      )
    )
    or
    pathCheck(cond.(NotExpr).getOperand(), v, branch.booleanNot())
    or
    pathCheck(cond.(ParenExpr).getExpr(), v, branch)
    or
    pathCheck(cond.(LogicalAndExpr).getAnOperand(), v, branch) and branch = true
    or
    pathCheck(cond.(LogicalOrExpr).getAnOperand(), v, branch) and branch = false
  }

  /** Holds if the statement block `block` always exits early. */
  private predicate exitsEarly(StmtBlock block) {
    exists(Stmt s | s = block.getAStmt() |
      s instanceof ThrowStmt or
      s instanceof ReturnStmt or
      s instanceof ExitStmt or
      s instanceof BreakStmt or
      s instanceof ContinueStmt
    )
  }

  /**
   * A read of a path variable that is guarded by a check that it does not
   * contain `..`, or that its normalized form starts with an expected prefix.
   */
  class PathCheckSanitizer extends Sanitizer {
    PathCheckSanitizer() {
      exists(If ifExpr, Variable v, boolean branch, VarReadAccess read |
        read = this.asExpr().getExpr() and
        read.getVariable() = v and
        pathCheck(ifExpr.getCondition(0), v, branch)
      |
        // Inside the branch where the check holds
        read.getParent+() = ifExpr.getABranch(branch)
        or
        // After an `if` statement whose failing branch exits early
        exitsEarly(ifExpr.getABranch(branch.booleanNot())) and
        exists(StmtBlock block |
          ifExpr.getParent+() = block and
          read.getParent+() = block and
          not read.getParent+() = ifExpr and
          ifExpr.getLocation().getEndLine() < read.getLocation().getStartLine()
        )
      )
    }
  }

  /**
   * An argument to a regular expression or date parsing method, which is
   * assumed to validate the value.
   */
  class RegexValidationSanitizer extends Sanitizer {
    RegexValidationSanitizer() {
      exists(InvokeMemberExpr ie, string type |
        ie.isStatic() and
        type = ie.getQualifier().(TypeNameExpr).getPossiblyQualifiedName().toLowerCase() and
        this.asExpr().getExpr() = ie.getAnArgument()
      |
        type = ["regex", "system.text.regularexpressions.regex", "text.regularexpressions.regex"] and
        ie.getLowerCaseName() = ["replace", "match", "ismatch", "matches"]
        or
        type = ["datetime", "system.datetime"] and
        ie.getLowerCaseName() = ["parse", "parseexact"]
      )
    }
  }

  /**
   * Holds if `nodeFrom` flows to `nodeTo` by reading a property of an object,
   * or by calling a string manipulation method on a string.
   */
  predicate additionalTaintStep(DataFlow::Node nodeFrom, DataFlow::Node nodeTo) {
    // `$request.Query.Name`
    exists(CfgNodes::ExprNodes::MemberExprCfgNode me |
      me = nodeTo.asExpr() and
      nodeFrom.asExpr() = me.getQualifier()
    )
    or
    // `foreach ($file in $response.files)`
    exists(CfgNodes::StmtNodes::ForEachStmtCfgNode forEach, BasicBlock bb, int i |
      nodeFrom.asExpr() = forEach.getIterableExpr() and
      bb.getNode(i) = forEach.getVarAccess() and
      nodeTo.asDefinition().definesAt(_, bb, i)
    )
    or
    // `$path.Trim()`
    exists(DataFlow::CallNode call |
      call = nodeTo and
      nodeFrom = call.getQualifier() and
      call.getLowerCaseName() =
        [
          "trim", "trimstart", "trimend", "substring", "replace", "tolower", "toupper",
          "tolowerinvariant", "toupperinvariant", "split", "normalize", "padleft", "padright"
        ]
    )
    or
    // `[System.IO.Path]::Combine($a, $b)` and `Join-Path $a $b`
    exists(DataFlow::CallNode call | call = nodeTo |
      systemIOStaticCall(call.asExpr().getExpr(), "path", ["combine", "join"]) and
      nodeFrom = call.getAnArgument()
      or
      call.asExpr().getExpr() instanceof JoinPath and
      nodeFrom = call.getAnArgument()
    )
  }
}
