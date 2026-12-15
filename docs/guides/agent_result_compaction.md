# Agent result compaction and recovery

RadIA's internal RTK reduces large results before the model's next decision. While retained, the
complete result remains the source of truth and can be recovered without repeating a build, test,
Git, or other tool.

## Configuration

Open **Tools > Options > Rad IA > General / Logs**.

| Profile | Behavior |
|---|---|
| `Off` | Sends complete results and disables budget envelopes. Use for rollback or diagnosis. |
| `Conservative` | Compacts eligible results and keeps a larger context margin. |
| `Balanced` | Recommended default. Uses the deterministic compactor with a smaller budget. |

**Maximum agent decision context characters** accepts 16,000 through 1,000,000 characters; the
default is 120,000. `RADIA_RESULT_COMPACTION_PROFILE` can temporarily override the persisted profile.

RTK works with incremental context: each decision receives only the four most recent steps, a periodic
summary, and recoverable references. The tool catalog is filtered by capability and objective.
Conversational history is not resent to the planner; the current objective and audited state are its
source of truth.

## Current rules

- DUnitX strips ANSI, groups consecutive repeated lines, and preserves the beginning, tail, failures,
  and errors.
- Git diff preserves headers and the beginning and tail of large diffs.
- Build preserves errors and fatals while limiting routine messages.
- Knowledge limits large content while preserving file, score, and provenance.
- Tools without a known rule pass through unchanged.
- A projection is applied only when it is smaller than the original JSON.
- Parsing or validation failure falls back to the original JSON.
- Runtime control trees prefer semantic paths and remove native duplicates when both represent the same
  form, without removing the window root.

## Preservation and recovery

For pure analysis, the planner should inspect the relevant sources and answer without compiler diagnostics
or a build unless explicitly requested. Required builds still validate mutations. Build results supply
current diagnostics, so reading stale compiler messages before every build adds no validation evidence.

Complete results are stored by session and step with SHA-256 and atomic writes. A session keeps its
100 newest artifacts within 64 Mi characters; reaching either limit evicts the oldest artifacts
instead of blocking new runs. An artifact accepts 8 Mi characters. Artifacts also expire after 14
days and cleanup runs when the plugin loads.

Compacted context reports `artifactId`, hash, size, and `fullResultAvailable`. The agent can use:

- `GetToolResultSummary` to confirm hash, size, and step;
- `GetToolResultRange` to recover up to 4,096 characters per call.

A response with `hasMore=false` completes recovery for that range. RadIA does not turn this tool result
into another artifact and, if the model immediately repeats the same read, returns structured guidance
to continue functional validation. A further repetition is still stopped by the safety limit.

Both tools enforce the active session and reject traversal, session spoofing, and invalid ranges.
Checkpoints, replay, UI, and validation gates preserve the reference. After retention evicts an old
artifact, the retrieval tools report that it is no longer available.

## Metrics and diagnostics

`/status agent` and `GetRadIAStatus` report the profile, recovery availability, and context limit. The
sanitized `AgentTokens` log separates context and catalog characters and records
`history=state-only` to confirm conversational history was not resent. Decision snapshots aggregate
counts, duration, and rule name only; they do not store code, prompts, arguments, or secrets.

When a run starts, awaits approval, completes, pauses, or fails, the local log also receives an
`agentRunSummary` event. It contains only an irreversible run identifier, state, normalized stop reason,
duration, decisions, tools, failures, repetitions, recoveries, and validation rejections. Token values are
provider-reported counters only; `usageStatus=unknown` explicitly identifies unavailable usage. The event
never contains the objective, prompt, arguments, results, paths, or original session and project identifiers.

Stable reasons distinguish completion, pending approval, pause, cancellation, a missing or partial decision,
an invalid plan, an empty tool, a repeated call, and duration, token, or cost limits. This classification is
independent from the human-readable message shown to the user.

Values include `completed`, `awaitingApproval`, `paused`, `cancelled`, `agentReportedFailure`, `planFailure`,
`emptyToolName`, `repeatedToolCall`, `durationLimit`, `tokenBudget`, and `costBudget`.

When an identical consecutive call repeats a tool that has just succeeded, the runtime reuses the prior
evidence and does not execute the tool again. The auditable step reports
`successful_result_already_available`, while `suppressedToolCallCount` measures the actual saving. A failed
call remains eligible for retry, and a strict user-configured repetition limit still takes precedence.

### Efficiency baseline

With logging enabled, generate a sanitized baseline from the latest runs:

```powershell
powershell.exe -ExecutionPolicy Bypass -File scripts\Measure-RadIA.AgentEfficiency.ps1 `
  -LastRuns 100 `
  -PairingKey create-project-delphi13-standard `
  -OutputPath Output\AgentEfficiencyBaseline.json
```

Compare another sample of the same workflow, provider, model, and configuration:

```powershell
powershell.exe -ExecutionPolicy Bypass -File scripts\Measure-RadIA.AgentEfficiency.ps1 `
  -LastRuns 100 `
  -PairingKey create-project-delphi13-standard `
  -BaselinePath Output\AgentEfficiencyBaseline.json `
  -OutputPath Output\AgentEfficiencyCurrent.json
```

The aggregator uses only the latest summary for each run without exporting `runId` values or paths. It
measures decisions, executed and suppressed tools, recovered repetitions, duration, first-decision latency,
and reported tokens. Runs with `usageStatus=unknown` are excluded from token averages, so unavailable usage
is never shown as zero. `PairingKey` identifies the same scenario, provider, model, and configuration; only
its truncated hash is written to evidence.

After capturing two samples with the same key and run count, apply the relative gate:

```powershell
powershell.exe -ExecutionPolicy Bypass -File scripts\Test-RadIA.AgentEfficiencyGate.ps1 `
  -BaselinePath Output\AgentEfficiencyBaseline.json `
  -CurrentPath Output\AgentEfficiencyCurrent.json `
  -OutputPath Output\AgentEfficiencyGate.json
```

By default, each sample must contain at least 20 runs, measure responsiveness in every run, and report token
usage for the same non-zero run count. The gate rejects increases above 20% for duration or first-decision
latency and above 10% for decisions, tools, or tokens. Thresholds are explicit script parameters; do not use
different keys or shrink the sample to make a regression pass.

Run the reproducible benchmark with:

```powershell
powershell.exe -ExecutionPolicy Bypass -File scripts\Test-RadIA.ResultCompaction.ps1
```

Historical viability evidence remains available through Git history and GitHub Releases.

For actual model calls through the installed Codex CLI and Delphi 13 native tools, run
`node scripts/Invoke-RadIA.RealModelBenchmark.mjs --repetitions=1` with Delphi closed first.
Use `--probe-fixtures` first to check scenario transitions without calling a model; this verifies the
units in the editor and disk. The fixed project program reports both values for independent assertions.
The supervisor opens its disposable project and tests comment completion, compiler repair, two-unit
edits, editor-only completion, and eight-file analysis. It requires authenticated CLI access and records
reported input, output, and cached tokens; deliberate request pacing is included in elapsed time.
Build tasks require saved buffers to match disk and the native build executable to pass assertions.
Compiling a separate copy of editor buffers alone does not prove that the IDE built the edited files.
Editor-only tasks must leave disk unchanged. Analysis must read all required files without truncation.
Provider rate limits and IDE interruptions remain explicit failures; they are never counted as savings.
Only pairs with verified completion on both sides enter efficiency comparisons. Fewer than 20 verified
pairs leave the formal efficiency gate unapproved; do not reduce its threshold or count failed builds.

The decision context retains four recent steps and up to 32 references to successful evidence.
Equivalent read arguments are normalized; ReadFile and SearchInFiles can reuse earlier evidence until
a recorded mutation or failure invalidates it. Status polling does not count as progress. Completion
requires every distinct prepared change to be applied. Equivalent previews count once only after a successful
application: the target files, base revisions and proposed revisions must all match. Different changes and
previews with incomplete revision metadata remain pending. A new successful progress step resets consecutive
completion rejections. Build requirements follow the execution contract, including in-memory workflows.
Manual step replay continues to execute the tool.
Explicit editor-only requests such as "in memory only" or "do not save to disk" disable the automatic
build requirement in the default contract. A caller-supplied contract remains authoritative.

Budget envelopes retain bounded patch identifiers, task filenames and buffer/proposed revisions so
the agent can save the correct reviewed buffer without fetching an entire large patch again.
Live editor reads remain fresh. Disk-read reuse is invalidated by saving, navigation, indexing and
project opening; knowledge-query progress ignores query/ranking changes when source evidence is unchanged.

Decision metrics include instructionEnvelopeCharacters, formatRepair, planCharacters, evidenceCharacters,
recentStepsCharacters and summaryCharacters. Section sizes count serialized JSON characters, including delimiters.
They are diagnostic character counts and must not be interpreted as provider token counts. The instruction envelope
includes fixed labels and format-repair instructions when used. No section contents are logged.

Balanced compaction keeps successful editor reads of up to 4096 serialized characters inline when the
unhalved per-result context allocation permits it. This avoids an extra model request merely to recover a
small source read. Large results and tight context budgets still use recoverable artifact envelopes.

Use scripts/Measure-RadIA.DecisionContext.ps1 -LogPath <log> to aggregate decision section sizes.
Missing metrics remain unavailable. Context subsections must not be added to the context total.

A completed Codex CLI process is reported as a provider response, including reported token usage,
not a local response-cache hit. CLI session recovery follows the same rule. Provider prefix-cache tokens
recorded by the real-model benchmark are a separate measurement and do not imply a free local response.

Small per-file persistence results are retained in RTK critical metadata, including failed saves.
The existing 1,024-character per-field cap applies. Larger results remain available through artifact recovery.

The default real-model matrix now has eight scenarios. It additionally checks local variable declarations,
Unicode marker and UTF-8 BOM preservation, and a stable public interface constant. Two repetitions across
two models and two revisions produce 64 trials and up to 32 verified pairs. A pilot can select tasks with
--tasks=2. These console fixtures do not certify inherited forms or third-party visual components.

To rebuild reports from a retained run without calling a model or opening Delphi, use:

```powershell
node scripts/Invoke-RadIA.RealModelBenchmark.mjs --report-only `
  --resume="path/to/retained-run"
```

The command preserves raw trials and recorded source references. Scenario means include verified runs
only; global efficiency comparisons require both paired runs to pass functional verification. Provider
disconnects remain failures. Zero reported tokens on a failed request do not prove zero consumption:
unavailable usage remains unknown. Reported totals across all attempts may omit unreported usage.

Run node scripts/Invoke-RadIA.RealModelBenchmark.mjs --validate-fixtures to compile all eight initial
fixtures without opening Delphi or calling models. Seven must compile. The compiler-error fixture must
fail specifically for MissingBenchmarkValue. The probe also checks that every scenario uses the same program.

Decision catalogs normalize JSON schema strings into schema objects while retaining their definitions.
Evidence memory holds older steps beyond the four recent steps, avoiding duplicate metadata for those steps.
Checkpoints and the UI retain complete history. Recovery references remain available for older results.

The --probe-batch-persistence mode verifies an initially closed task file. It checks that applying a
transaction leaves disk unchanged, grouped saving preserves the active editor, and the native executable
returns the expected values. This probe uses native tools without model calls.

Use --probe-designer for a disposable VCL PAS/DFM memory-only check. It applies a Pascal edit and a
live Caption change, checks both disk files remain unchanged, and reverts both edits. Pascal is compiled
in an independent copy with the original DFM; the changed live Designer property is verified separately.
This probe does not certify third-party components or claim an IDE project build.
