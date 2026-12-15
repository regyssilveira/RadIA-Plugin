# Autonomous execution contract

Every native run started with `/agent run` receives a local contract that is immutable for that session.
The contract complements the existing step, repetition, duration, token, cost, and context limits.

## Additional limits

The default contract limits a run to 32 affected files and 20 mutating operations and produces a summary
every five steps. The runtime checks operations and known paths before calling a tool; if a response
reveals additional files beyond the limit, the run also pauses immediately.

The periodic summary records step count, mutating operations, affected files, and the latest tool. It is
stored in the checkpoint and returns after `/agent resume`.

## Criteria and gates

The contract contains explicit completion criteria and required build and test flags. Under the default
contract, any mutation requires a successful `BuildProject` after the latest change. Journeys that enable
the test gate also require a later DUnitX run. A test run that fails always blocks completion.

An early completion attempt returns to the loop with recovery guidance. Three consecutive attempts that
ignore the gates fail the run.

## Safe pauses

The runtime pauses without expanding permissions when:

- the next known operation or file would exceed the contract;
- a tool returns ambiguity, an invalid request, a conflict, or a concurrent precondition failure;
- the user requests a pause.

Resume loads limits, criteria, gates, accumulated usage, summary, and steps directly from the checkpoint.
Older checkpoints without the new block receive the default contract; missing values are never converted
into broader limits.

## Live editor changes and disk builds

For several known files, `GetEditorContent` accepts `fileNames` (1–16 files) without changing the
active editor. It prefers live buffers and permits only open files or active-project units.
`maxTotalCharacters` bounds source content across the response (default 32768, maximum 65536);
`maxCharacters` still bounds each file. Check each revision, `truncated` and `remainingFileNames`
before treating the read as complete. Calls without `fileNames` retain the active-buffer behavior.

For a known file, the native agent uses `NavigateToFile` and `GetEditorContent` to read its exact
buffer and revision, without indexing the project just to reconstruct source. After applying a task
patch that requires a build, it saves only the affected task files through `SaveActiveFile` before
calling `BuildProject`. The optional `fileName` and `expectedRevision` arguments reject a changed
active file or stale revision before saving; legacy direct calls without arguments remain supported.
Existing consent policies still apply. Unrelated dirty buffers must not be saved.
The runtime suppresses a disk build when a native `ApplyPatch` result identifies an unsaved task
buffer, and returns `unsaved_task_buffers` with persistence guidance. Saving the identified file
clears that prerequisite. It does not silently save files or broaden consent.

Explicit editor-only objectives hide the save operation from the agent catalog and reject attempted
saves in the runtime. Their default contract skips disk builds. A malformed JSON decision receives
at most one format-repair request using the same state, without repeating already applied tools.
Both attempts retain their reported token usage and decision metrics. Provider errors, timeouts and
cancellations do not trigger this format repair.

Repeated knowledge queries returning the same file revisions and source content no longer count as
new progress merely because query text or ranking changed. Editor buffers are read fresh; they are
not blindly cached across user edits. Saving, navigation, indexing and project opening invalidate
reuse of older disk-read evidence.

## Final report

Completed, cancelled, or failed runs include `finalReport` in the snapshot. The report summarizes status,
message, steps, operations, affected files, build outcome, DUnitX counts, and pending items. This evidence
uses only already authorized tool results and does not run additional validation.

For multiple known buffers, the agent can use the existing PrepareMultiFilePatch and ApplyMultiFilePatch
transaction tools, followed by SaveTaskFiles and the required build. Every transaction file remains
subject to revision checks and task persistence validation. RevertMultiFilePatch changes buffers and
does not count as saving them. Save the resulting revisions before another disk build.
Editor-only tasks apply or revert without saving or building.

For an explicitly named task file changed by the native agent, SaveActiveFile and SaveTaskFiles pin a requested
revision to the successful patch or reversal revision when no later read observed different content. This repairs
model transcription mistakes without widening consent. The native atomic save still rejects concurrent changes.
Unpinned calls, implicit filenames, already saved files and revisions explicitly required in the objective retain
their existing behavior. Local history retains requested and executed arguments; decision context uses executed
arguments. The argumentsNormalized tool-step metric records only whether this normalization occurred.

FireDAC fixes, current Designer operations and other source-changing tools invalidate earlier builds,
tests and reusable source reads. Reapplying a patch does not prove persistence. The disk-build guard
requires explicit successful saves after ordinary patches, grouped patches and FireDAC changes or reversals.

A tool decision may supply completionMessage for the final BuildProject or buffer patch application.
The runtime uses it only after tool success, with no pending cancellation or pause, and after every
completion check passes. Missing build or test evidence keeps execution active. Other tools and older
providers continue to use a separate completion decision. The message must not claim unobserved details.

Retrying a prepared change does not require applying duplicate equivalent previews. Only a successful application
with matching target files, base revisions and proposed revisions satisfies those previews. Different changes,
incomplete metadata and failed applications still block completion. Copy preview identifiers exactly when retrying.
