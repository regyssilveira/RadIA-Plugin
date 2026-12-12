# AI agent rules and guidelines for RadIA

English | [Português do Brasil](agents.pt-BR.md)

All AI agents working in this codebase must follow the technical rules, Delphi compiler
constraints, and coding standards below.

## 1. Language and project standards

- **Communication:** Use **English (en-US)** by default for conversations, code explanations,
  pull request descriptions, and task documentation. An explicit user language preference takes
  precedence; a user may keep their conversation in Brazilian Portuguese or another language.
- **Acknowledging contributions and reports:** Before merging or closing a contributed PR or
  closing an issue, publish a specific thank-you in the author's stated preferred language.
  Otherwise, use the language the author used in the PR or issue. Never infer language from a
  name or nationality. Explain the outcome and link the resolving change when applicable.
  Check for an equivalent existing acknowledgement to avoid duplicates. Confirm publication
  before closing. If publication fails, leave the item open and tell the user. Use French for
  Yann (`yann-papouin`), as stated in issue #65. This author-language rule overrides default English.
- **Commits:** Write all commit messages in en-US following
  [the commit convention](docs/development/commit_convention.md).
- **Branches:** Follow `<type>/<short-description>` as documented in
  [the branch convention](docs/development/branch_convention.md).
- **Source code:** All source code, including classes, methods, records, variables, enums,
  internal comments, data schemas, and hardcoded AI prompts and templates, must be 100% en-US.
- **Architecture:** Apply SOLID, Clean Code, DRY, and KISS consistently.
- **Documentation is part of the product:** Every user-visible change must update its central
  reference, applicable task guide, UI hints, existing translation, and documentation tests in
  the same work. A feature is incomplete if users must read source code, a roadmap, or history
  to understand it. Follow [the documentation policy](docs/development/documentation_policy.md).
  English uses the default `.md` name; complete Portuguese counterparts use `.pt-BR.md`.

## 2. Delphi compiler constraints

### 2.1 String literals: 255-character limit (E2056)

No single-quoted string literal may exceed 255 characters. Split long prompts, payloads, and
text into smaller literals joined with `+`.

```pascal
LPrompt := 'This is the first part of a long prompt, kept below the literal limit. ' +
           'This second part is concatenated without exceeding that limit.';
```

### 2.2 Manual object memory management

Delphi has no traditional garbage collector for objects. Strings, interfaces, and dynamic arrays
are managed. Immediately protect locally created objects with `try..finally`, freeing them in
`finally`. Prefer `.Free`; use `FreeAndNil` only when the variable can be consulted afterward.

```pascal
LList := TList<string>.Create;
try
  LList.Add('Item');
finally
  LList.Free;
end;
```

### 2.3 Circular unit references (F2047)

Two units must not reference each other in their `interface` sections. Move at least one
reference into `implementation` when both units depend on each other.

### 2.4 Local variable declarations

Prefer the routine's `var` section before `begin`. Modern dcc32/dcc64 compilers (Delphi 10.3+)
support inline declarations, but keep the surrounding style consistent. Traditional declarations
must remain in the `var` scope before `begin`.

### 2.5 Desktop strings are indexed from 1

For safe desktop VCL string traversal, use `Low(S)` and `High(S)`.

```pascal
for LIndex := Low(LText) to High(LText) do
  ProcessChar(LText[LIndex]);
```

### 2.6 At most seven routine parameters

No function, procedure, or method may have more than seven parameters
(`community-delphi:TooManyParameters`). Group eight or more arguments into a logical parameter
record with a `Create` constructor, or a parameter object.

```pascal
TRadIAOAuthParams = record
  AuthUrl: string;
  TokenUrl: string;
  ClientId: string;
  ClientSecret: string;
  Port: Word;
  constructor Create(const AAuthUrl, ATokenUrl, AClientId, AClientSecret: string; const APort: Word);
end;
```

### 2.7 Linter and SonarQube rules

- **Imports:** Put units in `implementation` whenever possible. Keep imports in `interface` only
  when their types are required by exposed declarations, such as parameters or ancestors
  (`ImportSpecificity`, `UnusedImport`).
- **Encapsulation:** Never declare variable fields directly in a class's `public` section.
  Keep fields private or protected with an `F` prefix, and expose properties (`PublicField`).
- **Empty routines:** Avoid empty implementations. If inheritance or a VCL callback requires
  an empty routine, explain why in an English comment or add a harmless instruction (`EmptyRoutine`).
- **Cognitive complexity:** Keep each routine at or below 15. Avoid deeply nested conditionals,
  loops, and exception blocks. Extract small, single-responsibility helpers when necessary
  (`CognitiveComplexityRoutine`).

## 3. Naming and formatting

| Element | Prefix | Example |
|---|---|---|
| Classes | `T` | `TRadIAPromptTemplateManager` |
| Interfaces | `I` | `IRadIAProviderClient` |
| Records | `T` | `TRadIAPromptTemplate` |
| Private fields | `F` | `FTemplates` |
| Parameters | `A` | `const AName: string` |
| Local variables | `L` | `LTemplate` |
| Generic types | `T` | `TList<T>` |

### 3.1 Mandatory RadIA domain prefix

Every project-owned domain, utility, infrastructure, or UI class and interface must include
`RadIA` after `T` or `I`: `TRadIAService`, `IRadIAService`, `TRadIATextNormalizer`.
There are no exceptions for active RadIA classes or interfaces.

### 3.2 Source and layout filenames

Every `.pas` and `.dfm` file must use `RadIA.<Module>.<UnitName>` namespace casing, for example:

- Core: `RadIA.Core.Interfaces.pas`.
- IDE integration: `RadIA.OTA.Helper.pas`.
- Providers: `RadIA.Provider.Gemini.pas`.
- UI: `RadIA.UI.ChatPresenter.pas`.

Never create source or layout files without the `RadIA.` prefix.

### 3.3 No trailing whitespace

No edited or created file may contain trailing whitespace. Inspect and clean modified files
before the final build and commit. If a cleanup script such as `scratch/trim-whitespaces.ps1`
exists, run it before the final build.

### 3.4 Maximum source line length: 120 characters

Keep source lines, especially `.pas`, `.js`, and `.ts`, at or below 120 characters. Split long
instructions with appropriate indentation, line breaks, or concatenation operators.

```pascal
LResult := TRadIAExample.Create(
  LFirstParameter,
  LSecondParameter,
  LThirdParameter
);
```

## 4. Thread safety inside the IDE

RadIA runs inside `bds.exe`. Run lengthy operations, including HTTP calls to AI APIs, on background
threads. Every background-thread change to VCL or Edge WebView2 UI must use `TThread.Synchronize`
or `TThread.Queue`.

```pascal
TThread.Queue(nil,
  procedure
  begin
    FWebBrowser.Navigate(LUrl);
  end);
```

## 5. Build and validation

Before delivering modified code or completing a task:

1. Run `build.ps1` in PowerShell with the appropriate installed Delphi version to verify the
   main package. Example: `powershell.exe -ExecutionPolicy Bypass -File build.ps1 -DelphiVersion "23.0"`.
2. Tests are skipped by default. Pass `-Test` to compile and run `RadIATests.exe` (DUnitX).
   All tests must pass and no memory leaks may be reported.
   Example: `powershell.exe -ExecutionPolicy Bypass -File build.ps1 -DelphiVersion "23.0" -Test`.
3. If files under `Source/UI/Web` change, run `npx eslint` from the repository root and leave
   no lint errors.
4. Run `npm run test:docs` for documentation changes and relevant web/Delphi tests for UI changes.

## 6. WebView2 shutdown lifecycle

The plugin runs inside the Delphi IDE. Improper WebView2 destruction can deadlock COM or cause
access violations in `rtl290.bpl` while the IDE shuts down.

### 6.1 Dynamically created browsers must have a nil owner

Create every dynamic `TEdgeBrowser` or COM WebView2 descendant with `nil`, never `Self` or its
parent form/frame. Otherwise inherited VCL destruction can force synchronous COM cleanup after
the main message loop has begun stopping.

```pascal
FEdgeBrowser := TEdgeBrowser.Create(nil);
```

### 6.2 Never free WebView2 during IDE shutdown

In `Destroy` and `DestroyWnd`, check `GIsShuttingDown`. If true, never call `.Free` on a
`TEdgeBrowser`. Detach its parent only if needed and skip manual destruction. Windows reclaims
process memory, handles, and child WebView2 processes. Explicit COM destruction at that point
can hang the IDE for up to a minute or crash it.

```pascal
if not GIsShuttingDown then
begin
  if Assigned(FEdgeBrowser) then
    FreeAndNil(FEdgeBrowser);
end
else if Assigned(FEdgeBrowser) then
  FEdgeBrowser.Parent := nil; // Detach without invoking COM destruction.
```

### 6.3 Pin the plugin BPL

`TRadIAWizard.Create` increments the BPL module reference count through `GetModuleHandleEx`.
Its destructor decrements it only when `not GIsShuttingDown`. This keeps executable code mapped
while asynchronous network threads finish, preventing calls into unloaded memory.

## 7. SonarQube integration

Never use browser subagents, web page viewers, or HTML readers to access local SonarQube or
check code quality. Query reports, metrics, and issues only through the local REST API using
PowerShell or HTTP requests. Read credentials securely from `.env` or scratch files and do not
expose them in output.

### 7.1 No suppression bypasses

Never add suppression comments such as `// NOSONAR` or `{NOSONAR}` anywhere in this project.
They hide root causes, violate Clean Code, and trigger `community-delphi:NoSonar`. Fix the
cause instead: rename identifiers, remove dead code, extract methods, refactor `.dfm` components,
or introduce native wrappers as needed.
