# Release process

This guide defines RadIA's permanent publication process. Version-specific notes, artifacts, and evidence
belong in [GitHub Releases](https://github.com/regyssilveira/RadIA-Plugin/releases), not in product
documentation.

## 1. Prepare

1. Confirm that the working branch follows the [branch convention](branch_convention.md).
2. Update the version in `RadIA.rc`, `package.json`, and OTA registration.
3. Update only permanent documentation affected by the change.
4. Keep the [backlog](../project/backlog.md) limited to open work and the
   [roadmap](../project/roadmap.md) limited to future direction.
5. Regenerate the tool catalog:

```powershell
powershell.exe -ExecutionPolicy Bypass `
  -File scripts\Update-RadIA.RuntimeToolCatalog.ps1
```

## 2. Validate

The local entry point is `scripts\Invoke-RadIA.Release.ps1`. It defaults to `DryRun`, reuses the gates
below, and only prepares the installer and evidence under `Output\Distribution`. This mode does not
create a tag, push, install the plugin, or modify a GitHub release:

```powershell
powershell.exe -ExecutionPolicy Bypass `
  -File scripts\Invoke-RadIA.Release.ps1 `
  -DryRun `
  -SonarHostUrl "http://127.0.0.1:9000"
```

The supplied scanner report must belong exactly to `HEAD`; a SonarQube analysis from another commit is
rejected. Packages, installer, and evidence must also share the same version and commit. To keep
`DryRun` free from IDE mutations, it records the usage-gate plan; journeys that temporarily install the
plugin run only with `-Publish`, after explicit approval.

Run validations proportional to the delivery. A complete release requires:

```powershell
npx eslint
node --test --test-isolation=none Tests/Web/RadIA.Documentation.test.js
powershell.exe -ExecutionPolicy Bypass -File scripts\Test-RadIA.ReleaseUsage.ps1
```

`Test-RadIA.ReleaseUsage.ps1` is mandatory for every release. It runs complete DUnitX suites on Delphi
12 and 13, every template, startup/shutdown smoke on all three targets, and critical journeys on the
representative Delphi 13 Win32 target. It writes sanitized evidence under
`Output/Validation/ReleaseUsage`; any executed step that fails blocks publication.

The `regression` certification preserves all 49 flows on compatible targets but runs on demand. It is
mandatory for major releases and changes to the installer, WebView2, shutdown, session isolation,
security/consent, E2E infrastructure, or supported targets. During development use `targeted` with
`-ScenarioId` and `-TargetId`. See [Automated usage test matrix](usage_test_matrix.md).

Run the scanner **locally** and require a passing Quality Gate for the same revision. Builds, tests,
catalog, installer, and smoke tests must point to the same clean commit. Evidence must never be edited
manually to bypass a failure.

Use Delphi 12 (`-DelphiVersion "23.0"`) for static scanning. The current Delphi analyzer cannot parse
some newer Delphi 13 RTL constructs correctly and may report unused-symbol false positives. This choice
affects only the static parser: the gate still builds and tests both Delphi versions and runs compatibility
smoke on Delphi 12 Win32, Delphi 13 Win32, and Delphi 13 IDE64.

The coverage collector must be locally available. The build prefers `CodeCoverage_x32.exe`, ignores
offline cloud placeholders, and rejects success without a newly generated coverage report. Never reuse
an older report as release evidence.

Compatible-operation consent smoke selects the current **Allow category** action and requires it to be
enabled. It must not substitute the broader **Trust session** action when category consent is unavailable.

The GitHub Actions `SonarQube release gate` workflow is an optional manual repetition that depends on an
available registered Windows `self-hosted` runner. Pushes, pull requests, and tags do not start it. It
does not replace the local gate and must never block a release while waiting for external infrastructure.

## 3. Package

Build and validate the visual installer **locally**, before creating the tag. The package must include
supported Delphi 12 and 13 binaries, Web assets, the MCP bridge, manifest, and hashes. The installer
is the only required public artifact; evidence files remain under `Output/` and are not attached to
the release. GitHub Actions is only an optional manual validation: it does not generate the official
artifact and must never block publication.

Before smoke testing:

- close every instance of the target IDE;
- confirm the version, architecture, and installed BPL hash;
- test clean installation, upgrade, repair, and uninstall;
- validate Delphi 12 Win32, Delphi 13 Win32, and Delphi 13 IDE64;
- run `Test-RadIA.ProjectCreationNavigation.ps1` on Delphi 12 and 13 to prove that a newly created
  project can be opened and navigated immediately without a startup race;
- run `Test-RadIA.KnowledgeProjectTransition.ps1` on Delphi 12 and 13; the gate must close one project,
  open another, and navigate to its unit while `KnowledgeNotifier` is active;
- confirm startup, docking, chat, agent, terminal, and shutdown without orphan processes.

Scripts under `scripts/` are the executable source for detailed parameters and criteria. Results belong
under `Output/` or a temporary Git-ignored directory.

## 4. Publish

Only after explicit maintainer approval, run the same orchestrator with `-Publish`. This mode requires
the `main` branch, a clean worktree, and the existing `v<VERSION>` tag exactly at `HEAD`. Without
`-Publish`, no remote operation is allowed.

1. Commit and push the validated branch according to the [commit convention](commit_convention.md).
2. Integrate the same revision into `develop` and then `main` without rebuilding content manually.
3. Confirm that the local installer and its evidence belong to the exact `main` commit.
4. Create and push the annotated tag from `main`. Pushing the tag must not start the release workflow.
5. Immediately publish the local installer with `gh release create`; do not wait for GitHub to build artifacts.
6. Download the published installer and confirm that its SHA-256 matches the local evidence.
7. Confirm that the release contains only the installer and that its SHA-256 matches the local evidence.

Example for publishing the already validated artifact:

```powershell
gh release create v<VERSION> `
  ".\Output\Installer\RadIA-v<VERSION>-Setup.exe" `
  --verify-tag `
  --title "RadIA <VERSION>" `
  --notes-file ".\Output\Installer\release-notes-<VERSION>.md" `
  --latest
```

The `RadIA release` workflow can only be started manually. It provides independent validation when desired,
not the normal release path.

Do not copy release notes, audits, goals, results, or evidence into `docs`. History remains available in
releases and Git; `docs` must explain only the current product and how to maintain it.
