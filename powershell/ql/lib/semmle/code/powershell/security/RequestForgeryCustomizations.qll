/**
 * Provides default sources, sinks and sanitizers for reasoning about
 * server-side request forgery (SSRF) vulnerabilities, as well as extension
 * points for adding your own.
 */

private import powershell
private import semmle.code.powershell.dataflow.DataFlow
private import semmle.code.powershell.dataflow.flowsources.FlowSources
private import semmle.code.powershell.Cfg
private import semmle.code.powershell.security.Sanitizers

module RequestForgery {
  /**
   * A data flow source for server-side request forgery vulnerabilities.
   */
  abstract class Source extends DataFlow::Node {
    /** Gets a string that describes the type of this flow source. */
    abstract string getSourceType();
  }

  /**
   * A data flow sink for server-side request forgery vulnerabilities, that is,
   * the URL of an outbound HTTP request.
   */
  abstract class Sink extends DataFlow::Node {
    /** Gets a description of this sink. */
    abstract string getSinkType();

    /**
     * Gets the object (client or request) through which the request is sent, if any.
     * This is used to find credentials that are attached to the request.
     */
    DataFlow::LocalSourceNode getRequestObject() { none() }

    /**
     * Holds if the request made at this sink carries credentials, described by `kind`.
     */
    predicate hasCredentials(string kind) {
      objectCarriesCredentials(this.getRequestObject(), kind)
    }

    /**
     * Holds if this sink should allow for an implicit read of `cs` when
     * reached.
     */
    predicate allowImplicitRead(DataFlow::ContentSet cs) { none() }
  }

  /**
   * A data flow sink for server-side request forgery vulnerabilities against
   * Azure services, that is, the endpoint used by an Azure SDK client or Az cmdlet.
   */
  abstract class AzureSdkSink extends DataFlow::Node {
    /** Gets a description of this sink. */
    abstract string getSinkType();

    /**
     * Holds if this sink should allow for an implicit read of `cs` when
     * reached.
     */
    predicate allowImplicitRead(DataFlow::ContentSet cs) { none() }
  }

  /**
   * A sanitizer for server-side request forgery vulnerabilities.
   */
  abstract class Sanitizer extends DataFlow::Node { }

  /**
   * A source of remote user input, considered as a flow source for server-side
   * request forgery.
   *
   * Responses of outbound web requests are excluded, since these are usually
   * responses from a fixed, trusted endpoint.
   */
  class RemoteFlowSourceAsSource extends Source instanceof RemoteFlowSource {
    RemoteFlowSourceAsSource() {
      not this.(DataFlow::CallNode).getLowerCaseName() = webCmdletName() and
      not this.(DataFlow::CallNode).getLowerCaseName().matches("download%")
    }

    override string getSourceType() { result = RemoteFlowSource.super.getSourceType() }
  }

  /**
   * The HTTP request parameter of an HTTP-triggered PowerShell Azure Function,
   * for example `$Request` in a `run.ps1` that starts with `param($Request, $TriggerMetadata)`.
   */
  class AzureFunctionsHttpRequestSource extends Source {
    AzureFunctionsHttpRequestSource() {
      exists(Parameter p | p = this.asParameter() |
        not p instanceof PipelineParameter and
        (
          p.getFunction() instanceof TopLevelFunction and
          p.getLocation().getFile().getBaseName().toLowerCase() = "run.ps1" and
          p.getLowerCaseName() = ["request", "req"]
          or
          p.getAnAttribute().(TypeConstraint).getName().toLowerCase().matches("%httprequestcontext")
        )
      )
    }

    override string getSourceType() { result = "Azure Functions HTTP request" }
  }

  /** Gets the lower-case name of a web request cmdlet or one of its aliases. */
  string webCmdletName() {
    result = ["invoke-webrequest", "invoke-restmethod", "iwr", "irm", "curl", "wget"]
  }

  /**
   * Holds if the lower-case type name `name`, as written in the source, refers to the
   * fully-qualified lower-case type `fullName`. The `System.` prefix may be omitted, and an
   * unqualified name is accepted to account for `using namespace` statements.
   */
  bindingset[name, fullName]
  predicate typeNameRefersTo(string name, string fullName) {
    name = fullName
    or
    "system." + name = fullName
    or
    not name.matches("%.%") and fullName.matches("%." + name)
  }

  /** Gets the lower-case name of the type constructed by `ocn`, as written in the source. */
  string getConstructedTypeName(DataFlow::ObjectCreationNode ocn) {
    if ocn.asExpr().getExpr() instanceof ConstructorCall
    then
      result =
        ocn.asExpr()
            .getExpr()
            .(ConstructorCall)
            .getQualifier()
            .(TypeNameExpr)
            .getPossiblyQualifiedName()
            .toLowerCase()
    else result = ocn.getLowerCaseConstructedTypeName()
  }

  /** Holds if `ocn` constructs the type with fully-qualified lower-case name `fullName`. */
  bindingset[fullName]
  predicate constructs(DataFlow::ObjectCreationNode ocn, string fullName) {
    typeNameRefersTo(getConstructedTypeName(ocn), fullName)
  }

  /**
   * Gets the node that holds the `i`th constructor argument of `ocn`.
   *
   * For `[T]::new(a, b)` this is the argument itself. For `New-Object T(a, b)` and
   * `New-Object T -ArgumentList a, b` this is the argument list, and the argument is
   * obtained by an implicit read (see `constructorArgumentContent`).
   */
  DataFlow::Node getConstructorArgument(DataFlow::ObjectCreationNode ocn, int i) {
    if ocn.asExpr().getExpr() instanceof ConstructorCall
    then result = ocn.getArgument(i)
    else (
      i = [0 .. 10] and
      (
        result = ocn.getNamedArgument("argumentlist")
        or
        not ocn.hasNamedArgument("argumentlist") and
        result = ocn.getPositionalArgument(1)
      )
    )
  }

  /** Holds if `cs` is the content of the `i`th element of a `New-Object` argument list. */
  bindingset[i]
  predicate constructorArgumentContent(int i, DataFlow::ContentSet cs) {
    exists(DataFlow::Content::KnownPositionalContent c |
      cs.isKnownOrUnknownPositional(c) and
      c.getIndex().asInt() = i
    )
  }

  /**
   * Holds if `call` is a call to the static method `methodName` (lower-case) on the type
   * with fully-qualified lower-case name `fullTypeName`, for example `[System.Net.WebRequest]::Create(...)`.
   */
  bindingset[fullTypeName]
  predicate isStaticCall(DataFlow::CallNode call, string fullTypeName, string methodName) {
    exists(InvokeMemberExpr ime |
      ime = call.asExpr().getExpr() and
      ime.isStatic() and
      typeNameRefersTo(ime.getQualifier().(TypeNameExpr).getPossiblyQualifiedName().toLowerCase(),
        fullTypeName) and
      methodName = call.getLowerCaseName()
    )
  }

  /** Gets `e` with any surrounding parentheses or type conversions removed. */
  private Expr stripConversions(Expr e) {
    result = e and not e instanceof ParenExpr and not e instanceof ConvertExpr
    or
    result = stripConversions(e.(ParenExpr).getExpr())
    or
    result = stripConversions(e.(ConvertExpr).getExpr())
  }

  /** Holds if `e` is a constant string that equals `Authorization`, ignoring case. */
  private predicate isAuthorizationKey(Expr e) {
    stripConversions(e).getValue().asString().toLowerCase() = "authorization"
  }

  /**
   * Holds if an `Authorization` header is added to the header collection `headers`, for
   * example `$headers.Authorization = ...`, `$headers['Authorization'] = ...` or
   * `$headers.Add('Authorization', ...)`.
   */
  predicate authorizationHeaderSetOn(Expr headers) {
    exists(AssignStmt assign, Expr lhs | lhs = assign.getLeftHandSide() |
      lhs.(MemberExpr).getQualifier() = headers and
      lhs.(MemberExpr).memberNameMatches("Authorization")
      or
      lhs.(IndexExpr).getBase() = headers and
      isAuthorizationKey(lhs.(IndexExpr).getIndex())
    )
    or
    exists(InvokeMemberExpr call |
      call.getQualifier() = headers and
      call.getLowerCaseName() = ["add", "set", "tryaddwithoutvalidation"] and
      isAuthorizationKey(call.getArgument(0))
    )
  }

  /** Holds if `e` is the literal `$false`. */
  private predicate isFalse(Expr e) { stripConversions(e).(BoolLiteral).getBoolValue() = false }

  /** Holds if `e` is the literal `$null`. */
  private predicate isNull(Expr e) { stripConversions(e) instanceof NullLiteral }

  /**
   * Holds if credentials, described by `kind`, are attached to the client, handler or
   * request object `obj`.
   */
  private predicate credentialsSetOn(Expr obj, string kind) {
    exists(MemberExpr headers |
      headers.getQualifier() = obj and
      headers.getLowerCaseMemberName() = ["headers", "defaultrequestheaders"] and
      authorizationHeaderSetOn(headers) and
      kind = "an Authorization header"
    )
    or
    exists(AssignStmt assign, MemberExpr lhs |
      lhs = assign.getLeftHandSide() and
      lhs.getQualifier() = obj
    |
      lhs.memberNameMatches("Credentials") and
      not isNull(assign.getRightHandSide()) and
      kind = "credentials"
      or
      lhs.memberNameMatches("UseDefaultCredentials") and
      not isFalse(assign.getRightHandSide()) and
      kind = "default credentials"
    )
  }

  /**
   * Holds if credentials, described by `kind`, are attached to the object created at
   * `obj`, or to a handler used to construct it.
   */
  predicate objectCarriesCredentials(DataFlow::LocalSourceNode obj, string kind) {
    exists(DataFlow::Node use |
      obj.flowsTo(use) and
      credentialsSetOn(use.asExpr().getExpr(), kind)
    )
    or
    // `[System.Net.Http.HttpClient]::new($handler)`
    exists(DataFlow::ObjectCreationNode client |
      client = obj and
      constructs(client, "system.net.http.httpclient") and
      objectCarriesCredentials(client.getArgument(_).getALocalSource(), kind)
    )
  }

  /**
   * The URI argument of a call to `Invoke-WebRequest` or `Invoke-RestMethod` (or one of
   * their aliases).
   */
  class WebCmdletSink extends Sink {
    DataFlow::CallNode call;

    WebCmdletSink() {
      call.getLowerCaseName() = webCmdletName() and
      (
        this = call.getNamedArgument("uri")
        or
        not call.hasNamedArgument("uri") and
        this = call.getPositionalArgument(0)
      )
    }

    override string getSinkType() { result = "call to " + call.getLowerCaseName() }

    override predicate hasCredentials(string kind) {
      exists(DataFlow::Node headers | headers = call.getNamedArgument("headers") |
        (
          exists(HashTableExpr ht |
            ht = stripConversions(headers.asExpr().getExpr()) and
            isAuthorizationKey(ht.getAKey())
          )
          or
          exists(DataFlow::LocalSourceNode src, DataFlow::Node use |
            src = headers.getALocalSource() and
            src.flowsTo(use)
          |
            isAuthorizationKey(stripConversions(use.asExpr().getExpr()).(HashTableExpr).getAKey())
            or
            authorizationHeaderSetOn(use.asExpr().getExpr())
          )
        ) and
        kind = "an Authorization header"
      )
      or
      exists(string param | exists(call.getNamedArgument(param)) |
        param = "credential" and kind = "credentials"
        or
        param = "token" and kind = "a bearer token"
        or
        param = "usedefaultcredentials" and
        not isFalse(call.getNamedArgument(param).asExpr().getExpr()) and
        kind = "default credentials"
        or
        param = "authentication" and
        not call.getNamedArgument(param).asExpr().getExpr().getValue().asString().toLowerCase() =
          "none" and
        kind = "credentials"
      )
    }
  }

  /** The URI argument of `[System.Net.WebRequest]::Create(...)` and similar methods. */
  class WebRequestCreateSink extends Sink {
    DataFlow::CallNode call;

    WebRequestCreateSink() {
      (
        isStaticCall(call, "system.net.webrequest", ["create", "createhttp", "createdefault"])
        or
        isStaticCall(call, "system.net.httpwebrequest", ["create", "createhttp", "createdefault"])
      ) and
      this = call.getArgument(0)
    }

    override string getSinkType() { result = "call to WebRequest." + call.getLowerCaseName() }

    override DataFlow::LocalSourceNode getRequestObject() { result = call }
  }

  /** The URI argument of a `System.Net.Http.HttpRequestMessage` constructor. */
  class HttpRequestMessageSink extends Sink {
    DataFlow::ObjectCreationNode ocn;

    HttpRequestMessageSink() {
      constructs(ocn, "system.net.http.httprequestmessage") and
      this = getConstructorArgument(ocn, 1)
    }

    override string getSinkType() { result = "HttpRequestMessage constructor" }

    override DataFlow::LocalSourceNode getRequestObject() { result = ocn }

    override predicate allowImplicitRead(DataFlow::ContentSet cs) {
      not ocn.asExpr().getExpr() instanceof ConstructorCall and
      constructorArgumentContent(1, cs)
    }
  }

  /** The URI argument of a request method called on a `System.Net.Http.HttpClient`. */
  class HttpClientMethodSink extends Sink {
    DataFlow::CallNode call;
    DataFlow::ObjectCreationNode client;

    HttpClientMethodSink() {
      call.getLowerCaseName() =
        [
          "getasync", "getstringasync", "getbytearrayasync", "getstreamasync", "postasync",
          "putasync", "deleteasync", "patchasync"
        ] and
      client = call.getQualifier().getALocalSource() and
      constructs(client, "system.net.http.httpclient") and
      this = call.getArgument(0)
    }

    override string getSinkType() { result = "call to HttpClient." + call.getLowerCaseName() }

    override DataFlow::LocalSourceNode getRequestObject() { result = client }
  }

  /** The URI argument of a request method called on a `System.Net.WebClient`. */
  class WebClientMethodSink extends Sink {
    DataFlow::CallNode call;

    WebClientMethodSink() {
      exists(string name | name = call.getLowerCaseName() |
        // These method names are specific to `WebClient`
        name.regexpMatch("(download|upload)(string|data|file|values)(task)?(async)?")
        or
        name.regexpMatch("open(read|write)(task)?(async)?") and
        constructs(call.getQualifier().getALocalSource(), "system.net.webclient")
      ) and
      this = call.getArgument(0)
    }

    override string getSinkType() { result = "call to WebClient." + call.getLowerCaseName() }

    override DataFlow::LocalSourceNode getRequestObject() {
      result = call.getQualifier().getALocalSource()
    }
  }

  /**
   * A value assigned to a property that determines the address of a request, such as
   * `HttpClient.BaseAddress`, `WebClient.BaseAddress` or `HttpRequestMessage.RequestUri`.
   */
  class RequestAddressWriteSink extends Sink {
    CfgNodes::ExprNodes::MemberExprCfgNode target;

    RequestAddressWriteSink() {
      exists(CfgNodes::StmtNodes::AssignStmtCfgNode assign |
        assign.getLeftHandSide() = target and
        target.getExpr().(MemberExpr).getLowerCaseMemberName() = ["baseaddress", "requesturi"] and
        assign.getRightHandSide() = this.asExpr()
      )
    }

    override string getSinkType() {
      result = "write to " + target.getExpr().(MemberExpr).getLowerCaseMemberName()
    }

    override DataFlow::LocalSourceNode getRequestObject() {
      exists(DataFlow::Node q |
        q.asExpr() = target.getQualifier() and
        result = q.getALocalSource()
      )
    }
  }

  /**
   * Holds if the lower-case fully-qualified type name `name` is an Azure SDK client whose
   * first constructor argument is the service endpoint (or a connection string containing it).
   */
  bindingset[name]
  predicate isAzureSdkClientType(string name) {
    name.matches("azure.%client") and
    not name.matches(["azure.identity.%", "azure.core.%"])
    or
    // Unqualified names of well-known clients, used after `using namespace Azure...`
    name =
      [
        "secretclient", "keyclient", "certificateclient", "cryptographyclient", "blobserviceclient",
        "blobcontainerclient", "blobclient", "blockblobclient", "appendblobclient",
        "pageblobclient", "datalakeserviceclient", "datalakefilesystemclient", "queueserviceclient",
        "queueclient", "shareserviceclient", "shareclient", "sharedirectoryclient",
        "sharefileclient", "tableserviceclient", "tableclient"
      ]
  }

  /**
   * The endpoint argument of an Azure SDK client constructor, for example the vault URI of
   * `[Azure.Security.KeyVault.Secrets.SecretClient]::new($vaultUri, $credential)`.
   */
  class AzureSdkClientConstructorSink extends AzureSdkSink {
    DataFlow::ObjectCreationNode ocn;
    string typeName;

    AzureSdkClientConstructorSink() {
      typeName = getConstructedTypeName(ocn) and
      isAzureSdkClientType(typeName) and
      this = getConstructorArgument(ocn, 0)
    }

    override string getSinkType() { result = typeName + " constructor" }

    override predicate allowImplicitRead(DataFlow::ContentSet cs) {
      not ocn.asExpr().getExpr() instanceof ConstructorCall and
      constructorArgumentContent(0, cs)
    }
  }

  /**
   * An argument of an Az PowerShell cmdlet that determines which Key Vault, storage account
   * or URI the cmdlet sends authenticated requests to.
   */
  class AzCmdletEndpointSink extends AzureSdkSink {
    DataFlow::CallNode call;

    AzCmdletEndpointSink() {
      exists(string name | name = call.getLowerCaseName() |
        name = "new-azstoragecontext" and
        (
          this =
            call.getNamedArgument([
                "storageaccountname", "blobendpoint", "queueendpoint", "tableendpoint",
                "fileendpoint", "endpoint", "connectionstring"
              ])
          or
          not call.hasNamedArgument(["storageaccountname", "connectionstring"]) and
          this = call.getPositionalArgument(0)
        )
        or
        name.regexpMatch("[a-z]+-azkeyvault(secret|key|certificate)") and
        (
          this = call.getNamedArgument("vaultname")
          or
          not call.hasNamedArgument(["vaultname", "inputobject", "id", "resourceid"]) and
          this = call.getPositionalArgument(0)
        )
        or
        name = "invoke-azrestmethod" and
        this = call.getNamedArgument("uri")
      )
    }

    override string getSinkType() { result = "call to " + call.getLowerCaseName() }
  }

  /**
   * Holds if taint propagates from `pred` to `succ` in a way that is specific to
   * server-side request forgery.
   */
  predicate additionalTaintStep(DataFlow::Node pred, DataFlow::Node succ) {
    // A property read on a tainted object, for example `$Request.Query.url`.
    exists(CfgNodes::ExprNodes::MemberExprReadAccessCfgNode read |
      not read.getExpr().(MemberExpr).isStatic() and
      read = succ.asExpr() and
      read.getQualifier() = pred.asExpr()
    )
    or
    // Construction of a URI from a tainted string
    exists(DataFlow::ObjectCreationNode ocn |
      constructs(ocn, ["system.uri", "system.uribuilder"]) and
      pred = ocn.getAnArgument() and
      not pred = ocn.getConstructedTypeNode() and
      succ = ocn
    )
    or
    // String manipulation methods
    exists(DataFlow::CallNode call |
      call.getLowerCaseName() =
        [
          "trim", "trimstart", "trimend", "replace", "substring", "tolower", "toupper",
          "tolowerinvariant", "toupperinvariant", "insert", "remove", "normalize", "split"
        ] and
      pred = call.getQualifier() and
      succ = call
    )
    or
    exists(DataFlow::CallNode call |
      (
        isStaticCall(call, "system.string", ["format", "concat", "join"])
        or
        isStaticCall(call, "system.uri", ["escapeuristring", "unescapedatastring"])
      ) and
      pred = call.getAnArgument() and
      succ = call
    )
  }

  /** A parameter with a simple type, such as an integer or a GUID. */
  class TypeSanitizer extends Sanitizer instanceof SimpleTypeSanitizer { }

  /** A parameter whose value is restricted by a validation attribute. */
  class ValidateAttributeSanitizer extends Sanitizer {
    ValidateAttributeSanitizer() {
      exists(Parameter p |
        p.getAnAttribute().(Attribute).getAName() = ["ValidateSet", "ValidatePattern"] and
        this.asParameter() = p
      )
    }
  }

  /**
   * Holds if `s` is a string that starts with a URL scheme and a fixed host name, followed by
   * a path, query or fragment separator, such as `https://contoso.com/`.
   */
  bindingset[s]
  private predicate hasFixedHostPrefix(string s) {
    s.regexpMatch("(?is)[a-z][a-z0-9+.\\-]*://[^/?#$`{]+[/?#].*")
  }

  /** Gets the left-most operand of a chain of `+` operations rooted at `e`. */
  private Expr getLeftMostOperand(Expr e) {
    if stripConversions(e) instanceof AddExpr
    then result = getLeftMostOperand(stripConversions(e).(AddExpr).getLeft())
    else result = stripConversions(e)
  }

  /** Holds if the string expression `e` starts with a constant scheme and host. */
  private predicate startsWithFixedHost(Expr e) {
    hasFixedHostPrefix(e.(StringConstExpr).getValueString())
    or
    hasFixedHostPrefix(e.(ExpandableStringExpr).getUnexpandedValue())
  }

  /**
   * A string built from a constant prefix that fixes the scheme and host, such as
   * `"https://contoso.com/api/$path"`, `"https://contoso.com/?q=" + $q` or
   * `"https://contoso.com/{0}" -f $id`. User input in such strings can only affect the
   * path, query or fragment of the URL.
   */
  class FixedHostStringSanitizer extends Sanitizer {
    FixedHostStringSanitizer() {
      exists(Expr e | e = this.asExpr().getExpr() |
        startsWithFixedHost(e)
        or
        e instanceof AddExpr and
        startsWithFixedHost(getLeftMostOperand(e))
        or
        startsWithFixedHost(stripConversions(e.(FormatExpr).getLeft()))
      )
    }
  }

  /**
   * Holds if `e` is a read of `v`, or of a property of `v` (such as `$uri.Host`).
   */
  private predicate isReadOf(Expr e, Variable v) {
    stripConversions(e).(VarReadAccess).getVariable() = v
    or
    stripConversions(e).(MemberExpr).getQualifier().(VarReadAccess).getVariable() = v
  }

  /**
   * Holds if the condition `cond` is true only when `v` (or a property of it) is equal to,
   * or contained in, a set of allowed values.
   */
  private predicate isAllowListCheck(Expr cond, Variable v) {
    exists(Expr c | c = stripConversions(cond) |
      exists(BinaryExpr cmp | cmp = c |
        (cmp instanceof EqExpr or cmp instanceof CEqExpr or cmp instanceof LikeExpr) and
        isReadOf(cmp.getAnOperand(), v)
        or
        cmp instanceof InExpr and isReadOf(cmp.getLeft(), v)
        or
        cmp instanceof ContainsExpr and isReadOf(cmp.getRight(), v)
      )
      or
      exists(InvokeMemberExpr call |
        call = c and
        call.getLowerCaseName() = "contains" and
        isReadOf(call.getArgument(0), v)
      )
      or
      isAllowListCheck(c.(LogicalAndExpr).getAnOperand(), v)
    )
  }

  /**
   * A read of a variable inside the `then` branch of an `if` statement whose condition
   * checks the variable against an allow-list, for example:
   * ```powershell
   * if ($AllowedHosts -contains $uri.Host) { Invoke-WebRequest -Uri $uri }
   * ```
   */
  class AllowListCheckSanitizer extends Sanitizer {
    AllowListCheckSanitizer() {
      exists(If ifStmt, int i, Variable v, VarReadAccess read |
        isAllowListCheck(ifStmt.getCondition(i), v) and
        read = this.asExpr().getExpr() and
        read.getVariable() = v and
        read.getParent+() = ifStmt.getThen(i)
      )
    }
  }
}
