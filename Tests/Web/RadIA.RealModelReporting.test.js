const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const process = require('node:process');
const test = require('node:test');

const repositoryRoot = path.resolve('.');
const script = path.join(repositoryRoot, 'scripts', 'Invoke-RadIA.RealModelBenchmark.mjs');

function trial(variant, pairId, overrides = {}) {
  return {
    variant, pairId, model: 'fixture-model', scenario: 'fixture-task', status: 'completed',
    concluded: true, verification: { passed: true }, failure: null,
    decisionCount: 10, toolCallCount: 8, transportToolCallCount: 0,
    inputTokens: 90, outputTokens: 10, cachedInputTokens: 20, totalTokens: 100,
    durationMs: 1000, firstDecisionDurationMilliseconds: 100,
    ...overrides,
  };
}

function withReportFixture(rows, inspect) {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'radia-report-only-'));
  try {
    const originalResults = JSON.stringify(rows, null, 2);
    const manifest = JSON.stringify({ baseline: 'recorded-before', candidate: 'recorded-after' });
    fs.writeFileSync(path.join(directory, 'results.json'), originalResults);
    fs.writeFileSync(path.join(directory, 'manifest.json'), manifest);
    const result = spawnSync(process.execPath, [script, '--report-only', `--resume=${directory}`], {
      cwd: repositoryRoot, encoding: 'utf8', timeout: 5000,
      env: { ...process.env, APPDATA: '' },
    });
    assert.equal(result.status, 0, result.stderr || result.stdout);
    assert.match(result.stdout, /without model or IDE calls/u);
    assert.equal(fs.readFileSync(path.join(directory, 'results.json'), 'utf8'), originalResults);
    assert.equal(fs.readFileSync(path.join(directory, 'manifest.json'), 'utf8'), manifest);
    assert.equal(fs.existsSync(path.join(directory, 'baseline')), false);
    assert.equal(fs.existsSync(path.join(directory, 'candidate')), false);
    const report = fs.readFileSync(path.join(directory, 'report.md'), 'utf8');
    assert.match(report, /Baseline: recorded-before\. Candidate: recorded-after\./u);
    inspect(JSON.parse(fs.readFileSync(path.join(directory, 'summary.json'), 'utf8')),
      JSON.parse(fs.readFileSync(path.join(directory, 'candidate-efficiency.json'), 'utf8')), report, directory);
  } finally {
    assert.equal(path.dirname(path.resolve(directory)), path.resolve(os.tmpdir()));
    assert.ok(path.basename(directory).startsWith('radia-report-only-'));
    fs.rmSync(directory, { recursive: true, force: true });
  }
}

test('offline benchmark reporting retains failures without treating missing usage as savings', () => {
  const failed = { status: 'failed', concluded: false, verification: { passed: false },
    inputTokens: 0, outputTokens: 0, totalTokens: 0, decisionCount: 0, toolCallCount: 0 };
  withReportFixture([
    trial('baseline', 'verified'),
    trial('candidate', 'verified', { inputTokens: 50, totalTokens: 60, decisionCount: 6 }),
    trial('baseline', 'interrupted', { ...failed, failure: 'ide_interrupted: Delphi exited.' }),
    trial('candidate', 'interrupted', { ...failed,
      failure: 'stream disconnected before completion: error sending request for url' }),
  ], (summary, efficiency, report) => {
    assert.equal(summary.pairedVerifiedSamples, 1);
    assert.equal(summary.groups[0].baseline.providerFailures, 0);
    assert.equal(summary.groups[0].candidate.providerFailures, 1);
    assert.equal(summary.groups[0].candidate.samples, 2);
    assert.equal(summary.groups[0].candidate.verified, 1);
    assert.equal(summary.groups[0].candidate.totalTokens, 60);
    assert.equal(summary.groups[0].candidate.reportedTokensAcrossAllAttempts, 60);
    assert.equal(efficiency.sample.analyzedRuns, 1);
    assert.equal(efficiency.metrics.averageTotalTokens, 60);
    assert.match(report, /unavailable usage remains unknown/u);
  });
});

test('a completion rejected by functional verification cannot enter benchmark efficiency means', () => {
  withReportFixture([
    trial('baseline', 'verified'),
    trial('candidate', 'verified', { inputTokens: 50, totalTokens: 60 }),
    trial('baseline', 'wrong-answer', { concluded: false, verification: { passed: false } }),
    trial('candidate', 'wrong-answer', { concluded: false, verification: { passed: false }, totalTokens: 1 }),
  ], (summary, efficiency) => {
    assert.equal(summary.pairedVerifiedSamples, 1);
    assert.equal(summary.groups[0].candidate.unverifiedCompletions, 1);
    assert.equal(summary.groups[0].candidate.totalTokens, 60);
    assert.equal(efficiency.metrics.averageTotalTokens, 60);
  });
});

test('offline reporting requires an explicit retained-run directory', () => {
  const result = spawnSync(process.execPath, [script, '--report-only'], {
    cwd: repositoryRoot, encoding: 'utf8', timeout: 5000, env: { ...process.env, APPDATA: '' },
  });
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /requires --resume=<existing run directory>/u);
});

test('offline reporting cannot relabel measurements with a different candidate source', () => {
  withReportFixture([trial('baseline', 'verified'), trial('candidate', 'verified')], (...details) => {
    const directory = details[3];
    const summaryPath = path.join(directory, 'summary.json');
    const originalSummary = fs.readFileSync(summaryPath);
    const result = spawnSync(process.execPath,
      [script, '--report-only', `--resume=${directory}`, '--candidate=unrelated-source'], {
        cwd: repositoryRoot, encoding: 'utf8', timeout: 5000, env: { ...process.env, APPDATA: '' },
      });
    assert.notEqual(result.status, 0);
    assert.match(result.stderr, /cannot override recorded source references/u);
    assert.deepEqual(fs.readFileSync(summaryPath), originalSummary);
  });
});
