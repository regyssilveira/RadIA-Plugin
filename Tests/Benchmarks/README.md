# Real-model benchmark

This harness executes the native agent runtime against authenticated Codex CLI models and real
Delphi 13 MCP tools. It does not publish packages or change provider configuration.

Run from the repository root after closing Delphi:

```powershell
node scripts/Invoke-RadIA.RealModelBenchmark.mjs --pilot --models=gpt-5.6-luna
node scripts/Invoke-RadIA.RealModelBenchmark.mjs
node scripts/Invoke-RadIA.RealModelBenchmark.mjs --pilot --models=gpt-5.6-sol --tasks=0,1
node scripts/Invoke-RadIA.RealModelBenchmark.mjs --probe-save-build
```

The full matrix has two models, five scenarios, two repetitions and both source revisions.
The baseline defaults to the pre-correction production revision; the candidate defaults to HEAD.
Use `--baseline=<commit>` and `--candidate=<commit>` to record explicit comparison revisions.
`--variants=candidate` runs a candidate-only smoke; it is not paired efficiency evidence.
`--repetitions=3` expands the full matrix to 60 trials, allowing at least 20 common successful pairs
when the baseline cannot complete one scenario. Do not exclude failures from completion rates.
The order alternates between baseline-first and candidate-first. Each variant has the same
decision limit and timeout. Model access uses the existing authenticated session and consumes
real provider tokens. Defaults are recorded in `manifest.json`; account availability can differ.

Scenarios cover comment completion, compiler repair, two-unit edits, editor-only changes and
read-only multi-file analysis. All files belong to a disposable project under `Output/Validation`.
The host scopes mutations to the task units. Approval is preauthorized for this controlled fixture;
this benchmark does not measure interactive permission prompts.

Completion requires both native `completed` status and independent verification. Edited buffers
are copied into a separate directory, compiled and executed with assertions. Editor-only tasks
also require unchanged disk contents. Analysis tasks require the correct total and unchanged files.
Early failures are never counted as efficiency gains. Provider failures invalidate the comparison.

The CLI transport adds system-token overhead and may perform read-only tool calls; these are
reported separately from native runtime tools. Token usage comes from the actual provider events,
not a character estimate. Unreported usage on failed requests cannot be measured. The fixtures
do not prove behavior for third-party visual components or every IDE workflow.
Requests are deliberately paced by ten seconds; elapsed durations are not production UI latency.
The save/build probe uses no model and checks the same corrected buffer before and after saving
only the disposable task file. It restores that file after recording the results.

Results, snapshots, compiler logs and aggregate reports remain under the timestamped output
directory. Pilot, setup failures and preflight probes must not be pooled into the final sample.
Fixtures use CRLF, as required by RAD Studio. Task indexes are 0: comment, 1: compiler error,
2: two units, 3: editor only, and 4: analysis. A stopped full run can be resumed with
`--resume=Output/Validation/RealModelBenchmark/run-<timestamp>`; existing results are preserved.
The manifest history records supervisor revisions across resumes. A bridge connection rejected
before delivery may be retried; writes with an uncertain outcome are not retried automatically.

Portuguese: [README.pt-BR.md](README.pt-BR.md).
