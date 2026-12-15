# Operational reference of internal tools

This page explains RadIA's 214 internal tools: what each one does and at what stage
it is usually triggered.

The [generated catalog](runtime_tool_catalog.md) remains the technical source for registered names.
In the IDE, `/tools` is the final source because extensions and context can change the available list.

## How a tool is activated

A tool can be called in four ways:

1. **Agent mode:** the runtime chooses the tool necessary to fulfill the approved plan.
2. **Command `/tool`:** the user calls directly, for example `/tool GetIDEState`.
3. **MCP:** A local client runs `tools/call` after querying `tools/list`.
4. **Internal flow:** a RadIA visual action or composite step uses the same tool.

Reading tools typically run without confirmation. Writing, build, testing, Git,
Designer and debugger go through the risk policy and can request consent.

Groups with `Prepare`, `Apply` and `Revert` follow this cycle:

- `Prepare`: creates a preview and does not change the project;
- `Apply`: revalidates preconditions, requests consent when necessary and makes the change effective;
- `Revert`: undoes an application that is still valid and may also require consent.

## Workspace and editor

|Tool|What it does|When it is triggered|
|---|---|---|
|`GetIDEState`|Returns version, architecture and general state of the IDE.|At the beginning of an objective or when the agent needs to check current Delphi capabilities.|
|`GetActiveProject`|Identifies the active project and its authorized path.|Before design, build, test, Git, or generation operations.|
|`GetActiveUnit`|Identifies the active unit in the editor.|When the request refers to the file or code the user is viewing.|
|`ListOpenFiles`|Lists open files and available buffers.|To locate live context or avoid reading an outdated copy of the disk.|
|`ListProjectUnits`|Lists the units belonging to the active project.|In architectural analysis, dependency search and multi-file planning.|
|`GetEditorContent`|Reads the active buffer, or up to 16 named workspace buffers without navigation.|Before analysis or patch preparation. Optional fileNames and maxTotalCharacters group live reads; only open files and active-project units are allowed, with explicit truncation.|
|`SaveActiveFile`|Saves the task buffer through the IDE; optional fileName and expectedRevision pin the target.|After an approved task change that must be persisted before build or tests. Rejects a different active file or stale revision; never use for editor-only objectives.|
|`GetEditorSelection`|Reads the current editor selection.|In actions directed at a snippet, such as explaining, reviewing, testing or refactoring.|
|`GetCursorPosition`|Returns cursor file, row and column.|To contextualize errors, symbols, insertions and anchored revisions.|
|`GetCompilerMessages`|Collects structured errors and warnings.|After a build or when the objective involves fixing build failures.|

## Delphi environment

|Tool|What it does|When it is triggered|
|---|---|---|
|`GetDelphiEnvironmentProfile`|Returns a sanitized IDE, project, path, package, and library profile.|Before suggesting APIs, components, or migrations that depend on the Delphi environment.|

## Semantic code generation

|Tool|What it does|When it is triggered|
|---|---|---|
|`PrepareMissingMembers`|Finds interface contracts that a class has not implemented and prepares an idempotent patch with declarations and implementations.|When the agent must complete a class; after review, `ApplyPatch` requests consent and applies the change with undo.|

## Semantic index queries

|Tool|What it does|When it is triggered|
|---|---|---|
|`GetSemanticContext`|Returns indexed declarations and inheritance-resolved members for a Delphi symbol.|When the agent must understand a type beyond the current unit; Ghost Text, navigation, and DFM/PAS auditing use the same service automatically and return to bounded context when the engine is unavailable.|
|`FindSymbolReferences`|Finds confirmed Pascal and DFM declarations and references with file, line, and column.|When the user asks for usages or references; homonyms require a unit and ambiguous occurrences appear only when explicitly requested as candidates.|
|`GetTypeHierarchy`|Returns ancestors and descendants of an indexed Delphi type, including depth and external-type markers.|When the user or agent must understand inheritance before navigation, refactoring, or impact analysis; homonyms require a unit.|
|`PrepareRenameSymbol`|Prepares an exact semantic rename across Pascal and DFM files, including closed files and optional coordination of members across ancestors and overrides.|When the user requests a symbol rename; for hierarchies use `container`, `unit`, `includeHierarchy`, and `signature` for overloads. It always produces a preview for multi-file application and rollback.|
|`PrepareChangeSignature`|Prepares a transactional Delphi routine signature change across declarations, implementation, and proven calls.|When parameters must be added, removed, renamed, or reordered; it requires explicit mappings and new-argument bindings and blocks ambiguous references.|
|`PrepareExtractMethod`|Prepares the active selection as a transactional Delphi method extraction, inferring parameters and updating declaration, implementation, and call.|When a cohesive block inside a method should become another method; it requires a structurally safe selection, a class, and an unambiguous semantic identity and produces a reversible preview.|
|`PrepareMoveType`|Prepares a transactional Delphi type move between project units, including its declaration, methods, dependencies, and confirmed consumers.|When a top-level class, interface, record, or helper must change units; it blocks DFM, resources, private dependencies, ambiguous references, and interface cycles before creating a reversible preview.|

## Unified Delphi code validation

|Tool|What it does|When it is triggered|
|---|---|---|
|`ValidateDelphiCode`|Normalizes native rules, an optional compiler Check, isolated DelphiLint, and Sonar; it also returns available structured fixes.|When the user asks to validate the active unit or project; each source reports its state and required action.|

## Code validation fixes

|Tool|What it does|When it is triggered|
|---|---|---|
|`PrepareCodeValidationFix`|Converts a DelphiLint suggested fix into a bounded preview fingerprinted against current content.|After `ValidateDelphiCode` returns a fix; it only prepares the change. Applying still requires consent through `ApplyPatch` and remains reversible.|

## Curated Delphi guidance

|Tool|What it does|When it is triggered|
|---|---|---|
|`GetDelphiGuidance`|Returns versioned, citable Delphi rules filtered by environment and topic.|Before generating or reviewing code whose correctness depends on language, memory, threads, VCL, FMX, Designer, or IDE64.|

## DFM and Pascal consistency

|Tool|What it does|When it is triggered|
|---|---|---|
|`AuditActiveDfmPasConsistency`|Audits components, fields, classes, and events in the active form without changing files.|Before changing a form or when investigating streaming, handler, and field mismatch errors.|
|`PrepareDfmPasAuditFix`|Prepares a reviewable patch for a supported missing handler or field.|After the audit, only when a finding has a safe automatic fix; application and rollback use the existing patch tools.|

## Designer visual diff

|Tool|What it does|When it is triggered|
|---|---|---|
|`CaptureDesignerVisualSnapshot`|Captures active-form components, bounds, parent, selection, and allowlisted properties in memory.|Before and after an authorized visual proposal in the Form Designer.|
|`CompareDesignerVisualSnapshots`|Produces a timeline-ready before and after comparison of structure, layout, and properties.|After both captures and before deciding on the visual proposal.|
|`DecideDesignerVisualDiff`|Records a final acceptance or rejection without changing the Designer.|After reviewing the comparison; rejection leaves the Designer untouched.|
|`ClearDesignerVisualDiffArtifacts`|Clears snapshots and comparisons kept only in memory.|When ending the journey or when local visual artifacts are no longer needed.|

## Recovering compressed results

|Tool|What it does|When it is triggered|
|---|---|---|
|`GetToolResultSummary`|Returns hash, size and step of an integral result preserved by the agent.|When a compressed step reports a `artifactId` and the agent needs to verify its identity before retrieving content.|
|`GetToolResultRange`|Retrieves at most 4,096 characters from the full result without rerunning the original tool.|When the compressed context omitted a necessary piece of build, test, diff, or other stored result.|

## Project and installation health

|Tool|What it does|When it is triggered|
|---|---|---|
|`GetProjectHealth`|Consolidates configuration, build, messages, tests and maintenance signals from the active project.|At the beginning of a journey, before proposing improvements or to confirm that the project is ready to move forward.|
|`GetInstallationHealth`|Diagnoses the effective route, provider, CLI, MCP, terminal, chat, tools, and installation.|After installing or updating, during onboarding, or when a capability does not work.|
|`RunInstallationDeepDiagnostic`|Runs sanitized effective-CLI version/authentication probes and temporary external MCP handshakes.|Through `/doctor --deep`, after explicit consent, when the local diagnostic does not explain a real failure.|
|`GetRadIAStatus`|Returns a sanitized, filterable inventory of current RadIA configuration, availability, and readiness.|Using the command `/status`, when checking an installation or before providing configuration and support guidance.|
|`GetMemoryDiagnosticsStatus`|Checks FastMM5 directory, version, license acceptance and diagnostic DLL for current platform.|Before starting a memory diagnostic or when investigating why the resource is not ready.|
|`ConfigureMemoryDiagnostics`|Saves the user-supplied directory and explicit acceptance of the FastMM5 license, returning the resulting readiness.|Via the configuration wizard or by direct call after structural consent.|
|`PrepareMemoryInstrumentation`|Creates a preview with fingerprint to insert FastMM5 first into the project and enable diagnostics only in Debug.|Before changing the DPR, after confirming that FastMM5, platform and configuration are ready.|
|`ApplyMemoryInstrumentation`|Revalidates the fingerprint and applies the preview to the DPR live buffer with IDE Undo support.|After user structural review and consent, before diagnostic build.|
|`RevertMemoryInstrumentation`|Restore exactly the contents of the DPR captured before instrumentation.|At the end of a temporary session, on cancellations, and when the user undoes persistent instrumentation.|

## Reversible VCL runtime instrumentation

|Tool|What it does|When it is triggered|
|---|---|---|
|`PrepareRuntimeVclInstrumentation`|Analyze the active Debug VCL project and preview the authenticated runtime adapter without changing files.|Before automating `TLabel`, `TSpeedButton`, frames, or composite controls that are absent from the Win32 tree.|
|`ApplyRuntimeVclInstrumentation`|Apply the reviewed DPR change and create four isolated units under `.radia/runtime`.|After structural-write consent; the instrumented application publishes a bounded local endpoint while it runs.|
|`RevertRuntimeVclInstrumentation`|Restore the original DPR and remove only unchanged generated units.|When finishing or cancelling the runtime diagnosis or removing temporary instrumentation.|

## Comparable runtime performance

|Tool|What it does|When it is triggered|
|---|---|---|
|`BeginRuntimePerformanceMeasurement`|Start bounded CPU, memory, and window-responsiveness sampling for the prepared scenario and active session.|Immediately before running a `PrepareRuntimeScenario` preview, using a stable scenario key.|
|`CompleteRuntimePerformanceMeasurement`|Stop sampling and produce evidence only after the same scenario succeeds in the same session and build.|Immediately after `RunRuntimeScenario`; insufficient samples and changed sessions are rejected.|
|`CompareRuntimePerformanceEvidence`|Compare duration, CPU, peak working set/private bytes, and unresponsive samples across builds.|After replaying the same scenario key in a distinct session and build; it flags changes above 10% or worse responsiveness.|
|`CancelRuntimePerformanceMeasurement`|Stop active sampling without producing evidence.|When the scenario is cancelled or fails, or when the user abandons the measurement.|
| `InspectFireDACUsage` | Preserves legacy counters and returns the same structured project inventory. | For existing consumers and automations that still use the original name. |
| `InspectFireDACProject` | Inventories FireDAC components and relationships in bounded PAS and DFM files without executing SQL or collecting credentials. | When reviewing the data layer before specialized analysis. |
| `GetFireDACProjectReport` | Aggregates inventory and sanitized analysis of embedded FireDAC SQL. | When reviewing the FireDAC layer with navigable locations. |
| `AuditFireDACTransactions` | Audits transaction flows in bounded Pascal files without executing SQL or connecting to a database. | When locating potentially unsafe commit, rollback, or early-exit flows. |
| `InspectFireDACConfiguration` | Inspects bounded FireDAC configuration while discarding credentials and absolute paths. | When reviewing drivers, connection definitions, options, and libraries before execution. |
| `DiagnoseFireDACEnvironment` | Statically diagnoses DriverID and driver links without connecting or installing components. | When checking runtime configuration before running the application. |
| `AnalyzeFireDACThreadSafety` | Finds shared FireDAC components and unsafe UI access in bounded workers. | When reviewing parallel tasks before running database operations in the background. |
| `AnalyzeFireDACQuery` | Analyzes bounded SQL, statements, and placeholders without executing or returning the query text. | When reviewing a selected FireDAC query before any execution. |
| `ExplainFireDACQuery` | Structures facts, hypotheses, and limitations for AI explanation without echoing SQL. | When requesting an explanation grounded in deterministic query analysis. |
| `ExplainFireDACFinding` | Structures a finding for AI explanation without accepting free-form evidence or secrets. | When explaining impact and next steps without promoting hypotheses to facts. |
| `ValidateFireDACParameters` | Validates binding names, types, directions, sizes, and null state without executing SQL. | When locating inconsistent parameters before preparing a fix. |
| `GenerateFireDACRepositoryPreview` | Prepares a deterministic FireDAC repository unit without creating files. | When reviewing structure and ownership before adding a repository to the project. |
| `GenerateFireDACDataModulePreview` | Prepares a DataModule unit with explicit FireDAC connection ownership. | When reviewing connection infrastructure before creating the file. |
| `GenerateFireDACQueryPreview` | Prepares an isolated `TFDQuery` configuration unit without executing SQL. | When reviewing a typed query before adding it to the project. |
| `GenerateFireDACDTOPreview` | Prepares a minimal, deterministic DTO unit. | When reviewing the data contract before creating the file. |
| `GenerateFireDACTests` | Prepares a DUnitX fixture for the FireDAC artifact without writing it. | When planning automated coverage together with the data code. |
| `PrepareFireDACQueryOptimization` | Prepares an optimization plan without executing SQL and keeps gains without an execution plan as hypotheses. | After deterministic analysis and before any change or benchmark. |
| `PrepareFireDACThreadSafetyPlan` | Prepares a worker-isolation plan for connections, datasets, transactions, and UI. | After locating cross-thread sharing and before preparing a patch. |
| `PrepareFireDACParameterFix` | Prepares a proven accessor change, including required literal-value conversion. | After type validation; ambiguous or out-of-range conversions require an explicit reviewed patch. |
| `PrepareFireDACTransactionFix` | Prepares deterministic rollback insertion for a proven finding. | After the audit locates a handler without rollback and before consent. |
| `PrepareFireDACFix` | Routes a supported, proven FireDAC rule to its deterministic preparer. | From the fix action of a finding in the problems panel. |
| `ApplyFireDACFix` | Applies an Advisor-owned preview to editor buffers while its fingerprint remains valid. | After review and consent; save the reviewed revision before a disk build. |
| `RevertFireDACFix` | Reverts only an applied FireDAC fix with no later editor changes. | When the user undoes the fix or a later gate requests rollback. |
|`DiagnoseDelphiDependencies`|Check project paths and dependency manifests without installing components.|Before preparing a machine or repairing dependency-related build failures.|
|`AuditDelphiLocalization`|Find visible Pascal and DFM text that may move to `resourcestring`.|Before preparing a reviewable extraction or comparing languages.|
|`PrepareLocalizationExtraction`|Prepare an immutable patch that moves one active-unit literal to `resourcestring` without applying changes.|After selecting a candidate; application uses `ApplyPatch` with consent and reversal uses `RevertPatch`.|
|`ParseMemoryDiagnosticLog`|Interprets a limited and authorized FastMM5 log, grouping events, bytes, classes, stacks, lines and fingerprints.|After a diagnostic run or when importing a log located within the active workspace.|
|`PrepareMemoryDiagnosticSession`|Prepare a single preview with instrumentation, warm-up, repetitions and runtime scenario, without running the project.|When the user requests a full memory diagnosis and before execution consent.|
|`RunMemoryDiagnosticSession`|Instruments, compiles, starts only the supervised process, runs the scenario, collects the log, and restores the DPR.|After preview review and explicit consent for composite session.|
|`CancelMemoryDiagnosticSession`|Cancels build, scenario and only the process supervised by the active memory session.|When the user cancels or when the execution limit is reached.|
|`GetMemoryDiagnosticSessionStatus`|Informs the current phase, operational message, preview and cancellation status.|During a long session, via chat or MCP, to monitor progress without interfering with execution.|
|`CompareMemoryDiagnosticEvidence`|Compares baseline and verification of different builds under the same scenario and classifies as `fixed`, `improved`, `unchanged`, `regressed` or `incomparable`.|After applying a fix and repeating the original scenario exactly.|
|`PrepareMemoryDiagnosticFix`|Choose the first frame of the project, enter file, line, routine and allocation number and forward the edit to `PreparePatch`.|After selecting a leak or error group whose stack contains project code.|

## Navigation, symbols and project groups

|Tool|What it does|When it is triggered|
|---|---|---|
|`ListProjectGroupProjects`|Lists projects loaded into the current project group.|To understand solutions with separate executables, packages, libraries or tests.|
|`GetProjectDependencies`|Query the actual dependencies of the active project via OTA.|Before deciding build order, impact or relationship between projects.|
|`GetUnitSymbols`|Extracts classes, records, interfaces and routines from the active buffer with their lines.|To find statements without blindly searching text.|
|`GetEditorSemanticContext`|Summarizes the active unit, current symbol, imports, and nearby declarations.|Before explaining, fixing, testing, or completing code at the current editor position.|
|`NavigateToFile`|Opens a file belonging to a loaded project and positions the cursor.|When an analysis, error, or plan points to a specific file, row, and column.|
|`NavigateToSymbol`|Positions the editor on a symbol of the active unit.|After `GetUnitSymbols` or when the user asks to show a statement.|
|`NavigateToDevelopmentSurface`|Maps an intent or surface to Code or Design.|Between Code/Design stages.|
|`ListIDEActions`|Lists only actions available in the safe allowlist.|Before offering a visual action from the IDE.|
|`ExecuteIDEAction`|Performs an allowlisted action upon consent.|To open IDE panels or searches without fragile UI automation.|

File navigation is confined to open projects. Executing actions uses a fixed allowlist,
passes `execution` classification and does not accept arbitrary names received from the agent or MCP.

## Safe productivity artifacts

|Tool|What it does|When it is triggered|
|---|---|---|
|`PrepareApiDocumentation`|Previews deterministic `API.md` from the indexed public project API.|Before creating API documentation in the root or an authorized subdirectory.|
|`PrepareMockUnit`|Previews an isolated mock unit for an indexed interface.|When a test needs a compilable double without changing existing code.|
|`ApplyGeneratedArtifact`|Atomically creates the reviewed artifact and registers the unit only when requested.|After reviewing content, path, hash, and granting write consent.|
|`RevertGeneratedArtifact`|Removes the created artifact if its content remains unchanged.|To safely undo applied generation.|

## Project stack trace diagnostics

|Tool|What it does|When it is activated|
|---|---|---|
|`AnalyzeProjectStackTrace`|Imports Delphi, MadExcept, or EurekaLog traces and resolves frames across project units.|When a trace needs file, line, method, confidence, and a navigable target for each frame.|

## Clean uses analysis

|Tool|What it does|When it is activated|
|---|---|---|
|`PrepareCleanUses`|Prepares a conservative semantic removal of unused imports.|Before reviewing and applying cleanup through reversible patch infrastructure.|

## Thread and PPL safety

| Tool | What it does | When it is used |
|---|---|---|
| `AnalyzeThreadingRisks` | Detects unsafe VCL access and missing cancellation or exception handling. | Before modernizing background work. |
| `PrepareThreadModernization` | Validates safeguards and prepares a reviewable, reversible patch. | After every reported risk is fixed in the proposed block. |

## Existing API OpenAPI retrofit

| Tool | What it does | When it is used |
|---|---|---|
| `InventoryExistingApiRoutes` | Inventories DEXT minimal routes and controller attributes in existing units. | Before adding Swagger without recreating the project. |
| `PrepareOpenApiRetrofit` | Adds OpenAPI imports, metadata, and Swagger middleware through a reversible Startup-unit preview. | After reviewing the inventory and opening the existing Startup unit. |

## DEXT and form modernization

| Tool | What it does | When it is used |
|---|---|---|
| `PrepareDextFormModernization` | Requires validated migration, parity, a DEXT boundary, an extracted responsibility, and DFM/Pascal consistency before a multi-file preview. | When executing a reviewable DEXT adoption and decomposition batch. |
| `RecordDextFormModernizationGate` | Records build/test evidence and reverts an applied preview when either gate fails. | After applying and validating each batch. |

## Patch a file

|Tool|What it does|When it is triggered|
|---|---|---|
|`PreparePatch`|Produces preview and base hash for a change to a file.|After analysis and before any simple editing.|
|`ApplyPatch`|Revalidates the preview and applies the patch to the correct buffer or file.|After approval and consent of the proposed change.|
|`RevertPatch`|Restores previous content when preconditions remain valid.|When the user or agent decides to undo an applied patch.|

## Multi-file patches

The agent treats duplicate previews as one change only after a successful application with identical target files,
base revisions and proposed revisions. Different or incompletely identified changes remain pending. A failed
application never satisfies another preview. Retry using the exact identifier returned by the preparation tool.

|Tool|What it does|When it is triggered|
|---|---|---|
|`PrepareMultiFilePatch`|Creates a single preview for coordinated changes across multiple files.|In refactorings that cross units or require related changes.|
|`ApplyMultiFilePatch`|Applies the set after validating all files.|When the full preview has been approved and no files are out of date.|
|`RevertMultiFilePatch`|Reverses the set of files in a coordinated manner.|To fully undo an applied multi-file change.|

## Block reviews

|Tool|What it does|When it is triggered|
|---|---|---|
|`ListBlockReviews`|Lists revision-bound blocks and their current decisions.|After a single or multi-file preview publishes a review session.|
|`DecideBlockReview`|Records accept, reject, edit, or commented change requests without buffer mutation.|From gutter, menu, agent, chat, or MCP during review.|
|`ApplyBlockReviews`|Composes all decisions and applies files in one transaction.|When no block remains pending and write consent is granted.|
|`ClearBlockReviews`|Discards the session and decisions without changing files.|To cancel review or abandon a stale preview.|

## Development Transactions

|Tool|What it does|When it is triggered|
|---|---|---|
|`PrepareDevelopmentTransaction`|Assembles a transaction with code, project and Designer changes.|When an objective needs to change different surfaces as a single unit.|
|`ApplyDevelopmentTransaction`|Executes transaction steps and preserves rollback data.|After review of the composite operation and required permissions.|
|`RejectDevelopmentTransactionStep`|Rejects a pending step.|Before the selective application.|
|`RevertDevelopmentTransactionStep`|Reverses the last applied step.|No gradual rollback.|
|`RevertDevelopmentTransaction`|Undo the applied steps in a safe order.|When a compound transaction needs to be rolled back.|

## Project templates

|Tool|What it does|When it is triggered|
|---|---|---|
|`PreviewProjectTemplate`|Renders a template's tree and files without saving them.|When creating Console, VCL, FMX, Library, Package, DUnitX or DEXT server.|
|`CreateProjectFromTemplate`|Publishes the project prepared using staging and validations.|After the user approves the name, destination, template and preview.|
|`RevertCreatedProject`|Removes files created by the operation in a controlled manner.|When the creation needs to be undone and the hashes still match.|
|`OpenCreatedProject`|Open the project that was just created in the IDE.|Upon successful publication or by explicit request.|
|`ValidateCreatedProject`|Compiles and validates the generated project structure.|At the end of the creation flow or when the agent needs to confirm that the template works.|

## Project files

|Tool|What it does|When it is triggered|
|---|---|---|
|`PrepareAddProjectFile`|Prepares the creation and inclusion of a unit or form.|Before adding a new file to the project structure.|
|`PrepareRemoveProjectFile`|Prepares the removal of a unit or form.|Before deleting the reference and associated files.|
|`ApplyProjectFileChange`|Effective the prepared inclusion or removal.|After preview and structural consent.|
|`RevertProjectFileChange`|Restores the previous structure and files.|To undo an applied structural change.|

## Inline reviews

|Tool|What it does|When it is triggered|
|---|---|---|
|`PublishInlineReview`|Publishes an observation anchored to file, hash, and lines.|When a review finds an issue it should appear in the editor.|
|`ListInlineReviews`|Lists current inline revisions.|To resume an analysis or consult pending issues before applying corrections.|
|`PrepareInlineReviewFix`|Converts a review suggestion into a patch preview.|When the user decides to correct a published observation.|
|`ApplyInlineReviewFix`|Applies a suggestion anchored to the current review and removes the resolved tag.|After reviewing the block and consenting to the buffer change.|
|`RejectInlineReview`|Rejects a suggestion and removes its tag without changing the buffer.|When the user does not want to embed the suggested block.|
|`RemoveInlineReview`|Removes a specific revision without changing the code.|After resolving, discard or consider the observation invalid.|
|`ClearInlineReviews`|Clears the requested scope revisions.|When closing a review round or restarting analysis.|

## Build

|Tool|What it does|When it is triggered|
|---|---|---|
|`BuildProject`|Runs `make`, `build`, `check`, or `clean` with diagnostics from the current execution only.|To validate changes, reproduce errors, or meet the build gate.|
|`CancelBuild`|Requests co-op cancellation of the active build.|By the cancel button, by the agent or when a timeout is reached.|
|`GetBuildStatus`|Returns state, duration and result of the controlled build.|While the agent tracks the build or before starting another.|

## Form Designer inspection

|Tool|What it does|When it is triggered|
|---|---|---|
|`GetActiveForm`|Identifies the active form and its design context.|Before querying or modifying components.|
|`ListFormComponents`|Lists components, classes, basic properties, and hierarchy.|To understand the form and plan visual changes.|

## Form Designer Layout

|Tool|What it does|When it is triggered|
|---|---|---|
|`PrepareComponentLayout`|Creates preview of position, size, alignment or anchoring.|Before moving or resizing a component.|
|`ApplyComponentLayout`|Applies the layout after revalidating form and component.|After approval of the visual change.|
|`RevertComponentLayout`|Restores the previous layout.|When the visual change needs to be undone.|

## Form Designer Properties

|Tool|What it does|When it is triggered|
|---|---|---|
|`PrepareComponentProperty`|Prepares the move of a compatible property.|Before changing Caption, Text, Enabled, or another supported property.|
|`ApplyComponentProperty`|Sets the property in Living Designer.|After preview and consent.|
|`RevertComponentProperty`|Restores the property's previous value.|To undo an applied property change.|

## Form Designer Components

|Tool|What it does|When it is triggered|
|---|---|---|
|`PrepareAddFormComponent`|Prepares class, name, parent and position of a new component.|When the objective calls for the inclusion of a non-visual control or component.|
|`PrepareRemoveFormComponent`|Prepares for removal and captures the state required for rollback.|Before deleting an existing component.|
|`ApplyFormComponentChange`|Adds or removes the prepared component.|After Designer validation and structural consent.|
|`RevertFormComponentChange`|Reverses the addition or removal.|When component changes need to be undone.|

## Form Designer events

|Tool|What it does|When it is triggered|
|---|---|---|
|`PrepareFormEventHandler`|Prepares event method, signature, body and link.|When a component needs to respond to Click, Change or other supported event.|
|`ApplyFormEventHandler`|Creates the method and connects the event in a coordinated way.|After code and design change review.|
|`RevertFormEventHandler`|Removes or restores the previous method and link.|To undo the creation or change of the handler.|

## Debugger inspection

|Tool|What it does|When it is triggered|
|---|---|---|
|`GetDebuggerState`|Returns current state, process, thread, and location.|Before any debug command or during session monitoring.|
|`ListBreakpoints`|Lists breakpoints known by the IDE.|To understand where execution may stop or avoid duplication.|
|`GetCallStack`|Returns the stack for the current thread and frame.|When execution is paused and it is necessary to locate the source of a failure.|

## Debugger control

|Tool|What it does|When it is triggered|
|---|---|---|
|`PauseDebugging`|Requests to pause the running application.|When you need to inspect the current state.|
|`ContinueDebugging`|Resumes a paused session.|After completing the inspection or changing breakpoints.|
|`StepInto`|Advances by entering the called routine.|To follow a relevant call in detail.|
|`StepOver`|Executes the current line without entering calls.|To advance through the flow at the current routine level.|
|`StepOut`|Continue until you get out of your current routine.|When the internal analysis has finished and must return to the caller.|
|`StopDebugging`|Ends the debug session.|Upon completion of the diagnosis, cancel the objective or reach a terminal condition.|

## Breakpoints

|Tool|What it does|When it is triggered|
|---|---|---|
|`AddBreakpoint`|Adds a breakpoint to a valid file and line.|Before starting or continuing to note a specific point.|
|`RemoveBreakpoint`|Removes an existing breakpoint.|When the point is no longer needed or interferes with the flow.|
|`GetAdvancedBreakpointCapabilities`|Reports which advanced breakpoint features are actually available in Delphi 12 and 13 and explains OTA limitations.|Before configuring a condition, hit count, logpoint, thread, or exception filter, avoiding incompatible attempts.|
|`ConfigureBreakpoint`|Changes only supplied fields of an existing breakpoint and returns its previous configuration for rollback.|For conditional breakpoints, hit counts, or logpoints; it requires reversible-write consent and a path inside the project.|

## Session, expressions and watches

|Tool|What it does|When it is triggered|
|---|---|---|
|`EvaluateDebuggerExpression`|Evaluates a safe expression in the paused frame.|To query a variable, field or expression without calling code with side effects.|
|`AddDebuggerWatch`|Adds an expression to the controlled list of watches.|When a value must be tracked over several steps.|
|`RemoveDebuggerWatch`|Removes a controlled watch.|When the expression no longer needs to be monitored.|
|`ListDebuggerWatches`|Lists watches maintained by RadIA.|Before evaluating or rearranging the monitored set.|
|`EvaluateDebuggerWatches`|Evaluates the watches in the current frame.|After a pause or step to compare the observed values.|
|`StartDebugging`|Validates and queues the IDE's official Run action without blocking the MCP request.|After specific execution consent; while running, follow with `GetRuntimeDebugSession` and `WaitForDebuggerEvent`.|

## Project knowledge

|Tool|What it does|When it is triggered|
|---|---|---|
|`IndexProjectKnowledge`|Builds or updates the project's local index.|On the first search, after relevant changes or by explicit request.|
|`SearchProjectKnowledge`|Searches files and snippets and offers direct opening of the source in chat.|When the agent needs to locate context beyond the active unit.|
|`GetKnowledgeStatus`|Reports status, count and update of the index.|To decide if a search can be used or if it needs to be reindexed.|
|`GetKnowledgeDocument`|Retrieves chunks and offers direct opening of the source in chat.|After the search identifies a result that needs detailed reading.|
|`ClearProjectKnowledge`|Removes the rebuildable index from the project.|To fix inconsistencies, address privacy, or force reconstruction.|

## DUnitX Tests

|Tool|What it does|When it is triggered|
|---|---|---|
|`RunDUnitXTests`|Runs the authorized runner and interprets the NUnit XML report.|After the build or when the objective requires validating tests.|
|`CancelDUnitXTests`|Requests the end of test execution.|By user, agent or timeout.|
|`GetDUnitXStatus`|Returns execution progress, result, and artifacts.|While the agent monitors the tests or collects failures.|
|`PlanImpactedDUnitXTests`|Calculates and explains the smallest safe DUnitX fixture set affected by changed files.|Before development-time tests; it uses transitive dependencies and available coverage with a full-suite fallback.|
|`RunImpactedDUnitXTests`|Plans and runs affected fixtures or the full suite when a safe selection cannot be proven.|After a localized change; it never replaces the complete suites required by the release gate.|

## Code coverage

|Tool|What it does|When it is triggered|
|---|---|---|
|`GetCoverageSummary`|Reads block `stats` from the official Delphi Code Coverage report, confined to the active project.|After testing, when `CodeCoverage_Summary.xml` is available to record percentage, lines and files covered.|

## Debug timeline

|Tool|What it does|When it is triggered|
|---|---|---|
|`GetDebugTimeline`|Returns recent process, state, breakpoint, and memory events.|To follow the session without destructive polling and explain the debug sequence.|

## Runtime debugger correlation

|Tool|What it does|When it is triggered|
|---|---|---|
|`GetRuntimeDebugSession`|Returns session, real PID, project, executable, build and last sequence correlated.|After starting debugging and before observing or automating the application.|
|`WaitForDebuggerEvent`|Waits for process states without busy-wait and includes the stack when stall or exception occurs.|To synchronize the agent with exception, stop, termination, or future window discovery.|
|`CancelDebuggerWait`|Immediately stops active waiting.|When canceling the objective, switching projects, or ending debugging.|

## Secure discovery of the running application

|Tool|What it does|When it is triggered|
|---|---|---|
|`GetRuntimeWindows`|Lists authorized windows with opaque ID, process, class, sanitized text, owner, state and capabilities. In IDE64, the identity remains secure even when a Win32 application does not expose text.|After committing the runtime session and before preparing a visual scenario.|
|`GetRuntimeControlTree`|Returns the sanitized hierarchy of controls with their own window, without accepting or exposing `HWND`.|To find possible actions in a window returned by `GetRuntimeWindows`.|

## Limited runtime scenarios

|Tool|What it does|When it is triggered|
|---|---|---|
|`PrepareRuntimeScenario`|Validates actions, targets, capabilities, duration, repetitions and creates a preview with fingerprint. Targets that only appear after a previous action are dynamically validated at execution.|After discovery and before requesting consent to interact with the application.|
|`RunRuntimeScenario`|Revalidates the session and executes exactly the approved preview, restricting selectors to the visible and enabled root window of the correlated process.|After the user reviews the script; requires new consent for every execution.|
|`CancelRuntimeScenario`|Stops execution or an active wait without requesting consent.|By emergency stop button or command, by the agent or by the MCP.|
|`GetRuntimeScenarioStatus`|Returns state, repetition, current action, total completed and eventual failure.|To follow the script and collect its structured result.|

## Runtime visual capture

|Tool|What it does|When it is triggered|
|---|---|---|
|`CaptureRuntimeVisual`|Captures a bounded PNG of the visible, restored window owned by the current session PID, retains it in memory, and publishes before/after in the local chat card.|After `GetRuntimeWindows`: use `phase=before` before interaction and `phase=after` afterwards; every call requires consent.|

## Runtime diagnostic evidence

|Tool|What it does|When it is triggered|
|---|---|---|
|`CaptureRuntimeEvidence`|Records session, build, scenario, last event, stack and up to ten expressions in sanitized evidence identified by fingerprint.|Once when reproducing the crash and again, with `phase=verification`, after applying the fix and recompiling.|
|`CompareRuntimeEvidence`|Compares a failure evidence with a verification evidence and reports whether they are comparable and whether the failure has been removed.|After repeating the same scenario in a new session and in a different build; does not change code or replace human review.|

## Versioned runtime regressions

|Tool|What it does|When it is triggered|
|---|---|---|
|`PrepareRuntimeRegression`|Validates a scenario with repeatable selectors, rejects IDs linked to the session and creates the artifact preview.|After proving the correction and before writing the regression to the project.|
|`SaveRuntimeRegression`|Writes the preview to `.radia/runtime-scenarios/<id>.json` with schema, fingerprint and atomic writing.|After review and consent for reversible writing.|
|`RevertRuntimeRegression`|Restores the previous artifact or removes the file created by the corresponding application.|When the user undoes the recording still tracked by the current runtime.|
|`ListRuntimeRegressions`|Lists the active project's versioned scenarios.|To discover available regressions without running the application.|
|`PrepareSavedRuntimeScenario`|Validates artifact integrity, rebinds persisted selectors to the current session, and creates an executable preview.|After starting new debug session; execution continues in `RunRuntimeScenario` with its own consent and can repeat the script up to the versioned limit.|

## Local Git

|Tool|What it does|When it is triggered|
|---|---|---|
|`GetGitStatus`|Query branch and changes from the active project repository.|Before editing, reviewing, or staging a commit.|
|`GetGitDiff`|Returns the diff allowed for review.|To check the result of changes and select paths.|
|`PreviewGitCommit`|Prepares message, files and fingerprint without creating the commit.|When the target requests a reviewable local commit.|
|`CommitChanges`|Revalidates the preview and creates only the local commit.|After review, consent and fingerprint confirmation.|

## Delphi mentor

| Tool | What it does | When it is triggered |
|---|---|---|
| `ExplainSelectedDelphiCode` | Builds a level-aware explanation anchored to the current selection and cited rules. | From editor or chat when contextual Delphi teaching is requested. |

Selected content is used only for the current response. The tool returns `retained: false` and does not
store the selection as learning material.

## Legacy data access migration

| Tool | What it does | When it is triggered |
|---|---|---|
| `InventoryLegacyDataAccess` | Inventories BDE, ADO, and dbExpress references in the active project. | Before planning a FireDAC migration. |
| `PlanLegacyMigrationBatches` | Groups findings by technology and file into bounded batches. | After inventory, without starting a full rewrite. |
| `PrepareLegacyMigrationBatch` | Prepares a reversible preview only for deterministic replacements. | After reviewing batch risks and manual actions. |
| `ApplyLegacyMigrationBatch` | Applies a prepared batch and records its state in the migration session. | After review and consent, before the FireDAC, build, and DUnitX gates. |
| `RecordLegacyMigrationGate` | Records FireDAC, build, and DUnitX evidence fingerprints and reverts the batch when a gate fails. | After applying and validating each batch. |
| `GetLegacyMigrationReport` | Consolidates compatibility, gates, and pending manual actions. | During and at the end of migration. |
| `PlanDextAndFormModernization` | Plans DEXT and form decomposition without automatic rewriting. | After stabilizing the FireDAC batches. |

## Safe local database inspection

| Tool | What it does | When it is triggered |
|---|---|---|
| `InspectLocalSQLiteDatabase` | Reads tables, views, and columns from a workspace-local SQLite file without executing user SQL. | When the agent needs the local schema before proposing a query. |
| `CompareFireDACCodeWithSchema` | Compares typed FireDAC expectations with an authorized read-only local SQLite schema. | When validating tables, columns, types, and nullability without querying row data. |
| `GenerateFireDACSchemaReport` | Generates a sanitized FireDAC report from the local SQLite schema without querying rows. | When documenting tables, views, columns, and sensitive flags in the authorized database. |
| `PreviewLocalSQLiteQuery` | Runs one read-only query, limits results to 500 rows, and redacts sensitive columns in the grid and CSV. | After the user reviews the query; consent is required on every execution. |

## Trigger examples

By direct command:

```text
/tool GetIDEState
/tool SearchProjectKnowledge {"query":"IRadIAToolRegistry","maxResults":10}
/tool BuildProject {"mode":"check"}
```

By agent objective:

```text
/agent run localize a origem do erro, prepare a correção, valide o build e execute os testes
```

In this example, the agent can combine workspace read, local knowledge, patch, build,
compiler messages and DUnitX. Exact selection depends on the approved plan and results of
each step.

For MCP, first query `tools/list` and then use `tools/call`. Look
[MCP Integration](../guides/mcp_integration_guide.md).

## Important limits

- Presence in the catalog does not guarantee that the tool is valid in the current state of the IDE.
- Designer requires compatible form and design context.
- Evaluation and call stack require paused debugger and valid frame.
- Build, testing, execution, Git, and mutations may require consent.
- `Apply` and `Revert` depend on the identifier and preconditions produced by the previous step.
- Paths outside the workspace, outdated content, and unsupported operations are rejected.

SaveTaskFiles saves up to 16 task buffers using matching fileNames and expectedRevisions arrays.
All revisions are checked before writing. Each returned files entry reports saved and revision.
A false aggregate saved flag requires inspecting partial results before building.
The Delphi adapter checks each revision and saves on the IDE main thread without editor navigation.

Native patch application opens closed text modules without showing or activating their editor.
It changes buffers and does not fall back to writing a closed file directly. Grouped persistence saves
the target module without navigation. A modified associated editor outside the target causes that save
to be declined. An already persisted closed file is accepted only when its disk revision matches.

SaveActiveFile with expectedRevision uses the IDE's revision-checked persistence operation when available.
Calls without a revision retain the existing save behavior. A pinned save rejects a concurrent buffer edit.

Native agent orchestration can pin SaveActiveFile and SaveTaskFiles to its own successful patch or reversal
revision for an explicitly named, still-unsaved task file. A later read showing different content disables this
normalization. Explicit objective revisions and calls without a pin or filename are preserved. Native atomic
checks and write consent remain required; normalization never saves a concurrent edit or adds another file.
Requested and executed arguments remain available in local history, with the argumentsNormalized metric flag.

Closed-file text reads preserve UTF-8 or UTF-16 byte-order marks and use the Windows default ANSI code
page when unmarked bytes are not lossless UTF-8. Transactional writes reject character loss. See the
[semantic refactoring guide](../guides/semantic_refactoring.md) for legacy encoding limits.

Editor patch writes preserve the unchanged suffix and its final-line representation by replacing only the changed
UTF-8 byte range at character boundaries. Exact revision checks remain required before and after the write.

With Balanced result compaction, small successful GetEditorContent results stay inline up to 4096 serialized
characters when the unhalved per-result allocation permits. Larger reads and tight context budgets still use
artifact recovery. This avoids recovering a small source read through another model decision.

Source and Designer mutations invalidate earlier validation and reusable reads. Reverting a buffer
does not persist it; grouped and FireDAC reversals require explicit saving before a disk build.
