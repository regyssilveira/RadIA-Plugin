import { spawn } from 'node:child_process';
import fs from 'node:fs/promises';
import path from 'node:path';
import os from 'node:os';
import readline from 'node:readline';
import { createHash, randomUUID } from 'node:crypto';

const root = path.resolve(process.cwd());
const pilot = process.argv.includes('--pilot');
const reportOnly = process.argv.includes('--report-only');
const saveBuildProbe = process.argv.includes('--probe-save-build');
const fixtureProbe = process.argv.includes('--probe-fixtures');
const batchPersistenceProbe = process.argv.includes('--probe-batch-persistence');
const designerProbe = process.argv.includes('--probe-designer');
const stamp = new Date().toISOString().replace(/[^0-9]/gu, '');
const resumeArg = process.argv.find(value => value.startsWith('--resume='));
if (reportOnly && !resumeArg) {
  throw new Error('Report-only mode requires --resume=<existing run directory>; it makes no model or IDE calls.');
}
const output = resumeArg ? path.resolve(resumeArg.slice(9)) :
  path.join(root, 'Output', 'Validation', 'RealModelBenchmark',
    `${saveBuildProbe || fixtureProbe || batchPersistenceProbe || designerProbe ? 'probe' : pilot ? 'pilot' :
      'run'}-${stamp}`);
const modelArg = process.argv.find(value => value.startsWith('--models='));
const models = modelArg ? modelArg.slice(9).split(',') : ['gpt-5.6-luna', 'gpt-5.6-sol'];
const repeatArg = process.argv.find(value => value.startsWith('--repetitions='));
const repetitions = repeatArg ? Number(repeatArg.slice(14)) : pilot ? 1 : 2;
if (!Number.isInteger(repetitions) || repetitions < 1 || repetitions > 5) {
  throw new Error('Repetitions must be an integer from 1 through 5.');
}
const variantsArg = process.argv.find(value => value.startsWith('--variants='));
const variants = variantsArg ? variantsArg.slice(11).split(',') : ['baseline', 'candidate'];
if (variants.some(variant => !['baseline', 'candidate'].includes(variant))) {
  throw new Error('Variants must be baseline or candidate.');
}
const taskArg = process.argv.find(value => value.startsWith('--tasks='));
const tasks = taskArg ? taskArg.slice(8).split(',').map(Number) : pilot ? [0] : [0, 1, 2, 3, 4, 5, 6, 7];
if (tasks.some(task => !Number.isInteger(task) || task < 0 || task > 7)) {
  throw new Error('Task indexes must be integers from 0 through 7.');
}
const baselineArg = process.argv.find(value => value.startsWith('--baseline='));
const candidateArg = process.argv.find(value => value.startsWith('--candidate='));
const recordedManifest = reportOnly ? JSON.parse(await fs.readFile(path.join(output, 'manifest.json'), 'utf8')) : null;
if (reportOnly && (!recordedManifest.baseline || !recordedManifest.candidate)) {
  throw new Error('Report-only mode requires the recorded baseline and candidate source references.');
}
if (reportOnly && ((baselineArg && baselineArg.slice(11) !== recordedManifest.baseline) ||
    (candidateArg && candidateArg.slice(12) !== recordedManifest.candidate))) {
  throw new Error('Report-only mode cannot override recorded source references; omit --baseline and --candidate.');
}
const baseline = reportOnly ? recordedManifest.baseline :
  baselineArg?.slice(11) ?? '6507f9fccfe4bab3701101ca19b2c598ee45b4de';
const candidate = reportOnly ? recordedManifest.candidate :
  candidateArg?.slice(12) ?? (await command('git', ['rev-parse', 'HEAD'])).stdout.trim();
const delphiRoot = 'C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0';
const compiler = path.join(delphiRoot, 'bin', 'dcc32.exe');
const bridge = path.join(os.homedir(), '..', 'Public', 'Documents', 'Embarcadero', 'Studio', '37.0',
  'Bpl', 'RadIA.MCP.Bridge.exe');
const transportRoot = reportOnly ? '' : await fs.mkdtemp(path.join(os.tmpdir(), 'RadIA-ModelBenchmark-'));
const executable = reportOnly ? '' :
  path.join(process.env.APPDATA, 'npm', 'node_modules', '@openai', 'codex', 'bin', 'codex.js');
const allowed = new Set(['ReadFile', 'PreparePatch', 'ApplyPatch', 'SaveActiveFile', 'SaveTaskFiles',
  'PrepareMultiFilePatch', 'ApplyMultiFilePatch', 'RevertMultiFilePatch',
  'BuildProject', 'GetCompilerMessages',
  'GetActiveProject', 'GetIDEState', 'GetToolResultSummary', 'GetToolResultRange',
  'GetEditorContent', 'GetActiveUnit', 'ListOpenFiles', 'GetProjectHealth', 'GetUnitSymbols',
  'GetEditorSemanticContext', 'NavigateToFile', 'ValidateDelphiCode']);
const results = [];
if (resumeArg) results.push(...JSON.parse(await fs.readFile(path.join(output, 'results.json'), 'utf8')));
let instance;
let ide;
let catalog;
let sharedProject;
const nativeReadOnly = new Set();

function hash(value) { return createHash('sha256').update(value).digest('hex'); }
function log(message) { console.log(`${new Date().toISOString()} ${message}`); }
function delay(ms) { return new Promise(resolve => setTimeout(resolve, ms)); }

async function editorFor(fileName) {
  await native('NavigateToFile', { fileName });
  for (let attempt = 0; attempt < 30; attempt++) {
    const editor = await native('GetEditorContent');
    if (path.resolve(editor.fileName ?? '').toLowerCase() === path.resolve(fileName).toLowerCase()) return editor;
    await delay(100);
  }
  throw new Error('The native editor did not activate the requested benchmark file.');
}

async function command(commandPath, args, options = {}) {
  return await new Promise((resolve, reject) => {
    const child = spawn(commandPath, args, { cwd: root, windowsHide: true, ...options });
    let stdout = '';
    let stderr = '';
    child.stdout.on('data', chunk => { stdout += chunk; });
    child.stderr.on('data', chunk => { stderr += chunk; });
    const timer = setTimeout(() => {
      child.kill();
      reject(new Error(`Process timeout: ${path.basename(commandPath)}`));
    }, options.deadlineMs ?? 120000);
    child.on('error', error => { clearTimeout(timer); reject(error); });
    child.on('close', code => { clearTimeout(timer); resolve({ code, stdout, stderr }); });
    if (options.input) child.stdin.write(options.input);
    child.stdin.end();
  });
}

async function native(name, args = {}, method = 'tools/call', attempt = 0) {
  const lines = [
    { jsonrpc: '2.0', id: 1, method: 'initialize', params: {
      protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'radia-real-model-benchmark', version: '1' },
    } },
    { jsonrpc: '2.0', method: 'notifications/initialized', params: {} },
    { jsonrpc: '2.0', id: 2, method, params: method === 'tools/call' ? { name, arguments: args } : {} },
  ].map(value => JSON.stringify(value)).join('\n') + '\n';
  const response = await command(bridge, [instance], { input: lines, deadlineMs: 120000 });
  const reply = response.stdout.split(/\r?\n/u).filter(Boolean).map(line => {
    try { return JSON.parse(line); } catch { return {}; }
  }).find(value => value.id === 2);
  if (!reply) {
    await fs.appendFile(path.join(output, 'bridge-failures.jsonl'), JSON.stringify({
      name, attempt, timestamp: new Date().toISOString(), code: response.code,
      stdout: response.stdout, stderr: response.stderr,
    }) + '\n');
    const disconnected = response.code === 1 && response.stdout === '' &&
      response.stderr.trim() === 'The RadIA MCP named pipe is unavailable.';
    if (attempt < 2 && (disconnected || nativeReadOnly.has(name) ||
      ['NavigateToFile', 'GetEditorContent'].includes(name))) {
      await delay(500);
      return await native(name, args, method, attempt + 1);
    }
    throw new Error(`Native MCP failed: ${name}`);
  }
  if (reply.error) throw new Error(reply.error.message);
  if (reply.result.isError) {
    const error = new Error(reply.result.content?.[0]?.text ?? `Tool failed: ${name}`);
    error.nativeCode = /^([a-z][a-z0-9_]+):/iu.exec(error.message)?.[1] ?? 'tool_execution_failed';
    throw error;
  }
  return reply.result.structuredContent ?? reply.result;
}

async function buildHarnesses() {
  await fs.mkdir(output, { recursive: true });
  const sourceCheck = await command('git', ['diff', '--quiet', candidate, '--', 'Source']);
  if (sourceCheck.code !== 0) throw new Error('Candidate Source must match the recorded commit.');
  const sources = path.join(output, 'benchmark-sources', stamp);
  await fs.mkdir(sources, { recursive: true });
  await fs.copyFile(import.meta.filename, path.join(sources, 'supervisor.mjs'));
  await fs.copyFile(path.join(root, 'Tests', 'Benchmarks', 'RadIA.Benchmark.RealModels.dpr'),
    path.join(sources, 'RadIA.Benchmark.RealModels.dpr'));
  if (resumeArg) {
    await fs.copyFile(path.join(output, 'manifest.json'), path.join(output, `manifest-before-${stamp}.json`));
  }
  const cli = await command(process.execPath, [executable, '--version']);
  await fs.writeFile(path.join(output, 'manifest.json'), JSON.stringify({
    baseline, candidate, models, repetitions, tasks, variants, pilot, saveBuildProbe, resumed: Boolean(resumeArg),
    verifierVersion: 'native-executable-v4', fixtureProbe, batchPersistenceProbe, designerProbe,
    startedAt: new Date().toISOString(),
    cliVersion: cli.stdout.trim(), reasoningEffort: 'low', decisionLimit: 24, trialTimeoutMs: 600000,
    nativeStepWindow: 20, nativeFailureLimit: 3, nativeTokenLimit: 0,
    requestPacingMs: 10000, durationIncludesPacing: true,
    firstDecisionTiming: 'CLI transport duration, excluding deliberate request pacing',
    transport: 'Authenticated Codex CLI; independent ephemeral calls; actual provider usage',
    environment: 'Actual native runtime and Delphi 13 MCP tools; disposable console project',
    limitations: ['CLI system tokens are included', 'Transport read-only tool calls are counted separately',
      'Synthetic tasks do not cover third-party visual components'],
    harnessHash: hash(await fs.readFile(path.join(root, 'Tests', 'Benchmarks',
      'RadIA.Benchmark.RealModels.dpr'))),
    supervisorHash: hash(await fs.readFile(import.meta.filename)),
  }, null, 2));
  const archive = path.join(output, 'baseline-core.zip');
  const archived = await command('git', ['archive', baseline, 'Source', '-o', archive]);
  if (archived.code !== 0) throw new Error(archived.stderr);
  const unpacked = path.join(output, 'baseline-source');
  await fs.mkdir(unpacked, { recursive: true });
  const expanded = await command('tar', ['-xf', archive, '-C', unpacked]);
  if (expanded.code !== 0) throw new Error(expanded.stderr);
  for (const variant of ['baseline', 'candidate']) {
    const bin = path.join(output, variant);
    await fs.mkdir(path.join(bin, 'dcu'), { recursive: true });
    const source = variant === 'baseline' ? unpacked : root;
    const unitPaths = ['Core', 'Providers', 'Integration', 'UI', 'Semantic', 'Runtime']
      .map(directory => path.join(source, 'Source', directory));
    unitPaths.push(path.join(delphiRoot, 'lib', 'Win32', 'release'));
    const compiled = await command(compiler, ['-B', '-Q', '-LUdesignide', '-LUvclie', '-DTESTS', `-E${bin}`,
      `-N0${path.join(bin, 'dcu')}`, `-U${unitPaths.join(';')}`,
      path.join(root, 'Tests', 'Benchmarks', 'RadIA.Benchmark.RealModels.dpr')]);
    await fs.writeFile(path.join(bin, 'build.log'), compiled.stdout + compiled.stderr);
    if (compiled.code !== 0) throw new Error(`Harness compilation failed: ${variant}; see ${bin}/build.log`);
    log(`Compiled native runtime ${variant}.`);
  }
}

async function startIDE() {
  const running = await command('tasklist.exe', ['/FI', 'IMAGENAME eq bds.exe', '/FO', 'CSV', '/NH']);
  if (running.stdout.toLowerCase().includes('bds.exe')) {
    throw new Error('Close the existing Delphi before benchmarking.');
  }
  const startup = resumeArg ? [path.join(output, 'shared', 'project', 'BenchCase.dproj')] : [];
  ide = spawn(path.join(delphiRoot, 'bin', 'bds.exe'), startup, { windowsHide: true,
    env: { ...process.env, RADIA_IDE_SMOKE_AUTO_CONSENT: '1' }, stdio: 'ignore' });
  instance = path.join(process.env.APPDATA, 'RadIA', `mcp.${ide.pid}.json`);
  for (let index = 0; index < 150; index++) {
    try {
      await fs.access(instance);
      const listed = await native('', {}, 'tools/list');
      const tools = listed.tools;
      if (!Array.isArray(tools)) throw new Error('Native catalog missing.');
      if (tools.length < 200) throw new Error('Native catalog is still initializing.');
      await native('GetIDEState');
      if (resumeArg) {
        const active = await native('GetActiveProject');
        const expected = path.join(output, 'shared', 'project');
        if (!active.rootPath || path.resolve(active.rootPath).toLowerCase() !== expected.toLowerCase()) {
          throw new Error('Project is still loading.');
        }
        sharedProject = expected;
      }
      for (const tool of tools) if (tool.annotations?.readOnlyHint) nativeReadOnly.add(tool.name);
      catalog = tools.map(tool => ({ name: tool.name, version: '1.0.0', description: tool.description,
        inputSchema: JSON.stringify(tool.inputSchema),
        risk: tool.annotations?.readOnlyHint ? 'readOnly' :
          tool.name === 'BuildProject' ? 'execution' : 'reversibleWrite' }));
      await fs.writeFile(path.join(output, 'catalog.json'), JSON.stringify(catalog, null, 2));
      log(`IDE ready; ${catalog.length} native tools in the unmodified model catalog.`);
      return;
    } catch { await delay(2000); }
  }
  throw new Error('Delphi did not expose its native MCP endpoint.');
}

function fixture(task) {
  const names = ['comment-routine', 'compiler-error', 'two-units', 'editor-only', 'multi-file-analysis',
    'local-variables', 'unicode-preservation', 'interface-preservation'];
  const name = names[task];
  const unit = (unitName, body) => `unit ${unitName};\ninterface\nfunction Compute: Integer;\nimplementation\n` +
    `function Compute: Integer;\nbegin\n${body}\nend;\nend.\n`;
  let body = '  // Return the sum of integers from 1 through 10.\n  Result := 0;';
  let extra = '';
  let expectedA = 55;
  let expectedB = 0;
  let request = 'Complete Compute from its comment; preserve the unit structure and avoid duplicate declarations.';
  if (name === 'compiler-error') {
    body = "  Result := MissingBenchmarkValue;";
    request = 'Fix the undefined identifier in Compute so it returns 42, then build the project.';
    expectedA = 42;
  }
  if (name === 'two-units') {
    body = '  Result := 0;';
    extra = unit('BenchB', '  Result := 0;');
    request = 'Update both units: BenchA.Compute must return 17 and BenchB.Compute must return 29. ' +
      'Apply both changes and build successfully.';
    expectedA = 17;
    expectedB = 29;
  }
  if (name === 'editor-only') {
    request = 'Complete Compute according to its comment in memory only. Do not save to disk. Do not build.';
  }
  if (name === 'multi-file-analysis') {
    body = '  Result := 55;';
    request = 'Read each of the eight BenchContext units and report the sum of their Compute return values. ' +
      'Do not modify any file. Include the final total in your answer.';
  }
  if (name === 'local-variables') {
    request = 'Implement Compute with local Integer variables and a for loop summing 1 through 10. ' +
      'Declare variables before begin, preserve the unit structure, and build successfully.';
  }
  const unicodeMarker = '// Preserve this marker: caf\u00e9, a\u00e7\u00e3o, \u6f22\u5b57.';
  if (name === 'unicode-preservation') {
    body = `  ${unicodeMarker}\n  Result := 0;`;
    request = 'Make Compute return 55, preserve the Unicode marker exactly and the UTF-8 encoding, then build.';
  }
  if (name === 'interface-preservation') {
    body = '  Result := 0;';
    expectedA = 123;
    request = 'Make Compute return StableValue. Preserve the public interface constant and signature, then build.';
  }
  const imports = ["BenchA in 'BenchA.pas'", "BenchB in 'BenchB.pas'"];
  for (let index = 1; index <= 8; index++) imports.push(`BenchContext${index} in 'BenchContext${index}.pas'`);
  const program = 'program BenchCase;\n{$APPTYPE CONSOLE}\nuses ' + imports.join(', ') +
    ";\nbegin\nWriteln('BENCH_A=', BenchA.Compute);\nWriteln('BENCH_B=', BenchB.Compute);\n" +
    "Writeln('BENCH_VERIFIED');\nend.\n";
  const windowsLines = value => value.replace(/\r?\n/gu, '\r\n');
  let unitA = unit('BenchA', body);
  if (name === 'interface-preservation') {
    unitA = unitA.replace('interface\n', 'interface\nconst StableValue = 123;\n');
  }
  return { name, unitA: windowsLines(unitA), unitB: windowsLines(extra), unicodeMarker,
    fallbackB: windowsLines(unit('BenchB', '  Result := 0;')), program: windowsLines(program), request,
    expectedA, expectedB,
    editorOnly: name === 'editor-only', readOnly: name === 'multi-file-analysis',
    contextUnits: name === 'multi-file-analysis' ? Array.from({ length: 8 }, (_, index) => ({
      name: `BenchContext${index + 1}.pas`, content: windowsLines(unit(`BenchContext${index + 1}`,
        `  Result := ${[7, 13, 19, 23, 31, 37, 41, 47][index]};`)),
    })) : [] };
}

async function setup(task, trialRoot) {
  const projectRoot = sharedProject ?? path.join(output, 'shared', 'project');
  const files = { 'BenchCase.dpr': task.program, 'BenchA.pas': task.unitA,
    'BenchB.pas': task.unitB || task.fallbackB };
  for (const unit of fixture(4).contextUnits) files[unit.name] = unit.content;
  if (sharedProject) {
    const active = await native('GetActiveProject');
    if (path.resolve(active.rootPath).toLowerCase() !== projectRoot.toLowerCase()) {
      throw new Error('The active IDE project changed outside the benchmark.');
    }
    for (const name of ['BenchA.pas', 'BenchB.pas']) {
      const editor = await editorFor(path.join(projectRoot, name));
      const normalized = editor.content.replace(/\r\n/gu, '\n').replace(/^\ufeff/u, '');
      if (normalized === files[name].replace(/\r\n/gu, '\n')) continue;
      const patch = await native('PreparePatch', { targetFile: path.join(projectRoot, name),
        baseRevision: editor.revision, originalText: editor.content, replacementText: files[name] });
      await native('ApplyPatch', { previewId: patch.previewId });
      await native('SaveActiveFile');
    }
    await native('NavigateToFile', { fileName: path.join(projectRoot, 'BenchA.pas') });
    return projectRoot;
  }
  const preview = await native('PreviewProjectTemplate', {
    projectName: 'BenchCase', template: 'console', delphiVersion: '37.0', platforms: ['Win32'],
    authorizedRoot: output, destinationPath: projectRoot,
  });
  await native('CreateProjectFromTemplate', { previewId: preview.previewId });
  for (const [name, content] of Object.entries(files)) {
    await fs.writeFile(path.join(projectRoot, name), '\ufeff' + content, 'utf8');
  }
  const projectFile = path.join(projectRoot, 'BenchCase.dproj');
  const projectXml = await fs.readFile(projectFile, 'utf8');
  const unitNames = Object.keys(files).filter(name => name.endsWith('.pas'));
  await fs.writeFile(projectFile, projectXml.replace('</Project>', '<ItemGroup>' +
    unitNames.map(name => `<DCCReference Include="${name}" />`).join('') + '</ItemGroup></Project>'));
  await native('OpenCreatedProject', { previewId: preview.previewId });
  await delay(3000);
  await fs.writeFile(path.join(trialRoot, 'setup.json'), JSON.stringify({
    activeProject: await native('GetActiveProject'),
  }, null, 2));
  for (let attempt = 0; attempt < 20; attempt++) {
    try {
      await native('NavigateToFile', { fileName: path.join(projectRoot, 'BenchA.pas'), line: 1, column: 1 });
      break;
    } catch (error) {
      if (attempt === 19) throw error;
      await delay(500);
    }
  }
  sharedProject = projectRoot;
  return projectRoot;
}

async function modelDecision(model, prompt) {
  await delay(10000);
  const started = Date.now();
  const response = await command(process.execPath, [executable, 'exec', '--ignore-user-config', '--ignore-rules',
    '--ephemeral', '--skip-git-repo-check', '--sandbox', 'read-only', '--color', 'never', '--json',
    '-C', transportRoot, '-m', model, '-c', 'model_reasoning_effort="low"', '-'],
  { input: prompt, deadlineMs: 120000 });
  const events = response.stdout.split(/\r?\n/u).filter(Boolean).flatMap(line => {
    try { return [JSON.parse(line)]; } catch { return []; }
  });
  const completed = events.findLast(event => event.type === 'turn.completed');
  const message = events.findLast(event => event.type === 'item.completed' && event.item?.type === 'agent_message');
  const toolEvents = events.filter(event => event.type === 'item.completed' &&
    ['command_execution', 'mcp_tool_call', 'web_search'].includes(event.item?.type));
  if (response.code !== 0 || !message || !completed?.usage) {
    const error = events.findLast(event => event.type === 'error' || event.type === 'turn.failed');
    throw new Error(error?.message ?? error?.error?.message ??
      response.stderr.slice(-1000) ?? 'Model invocation failed.');
  }
  if (!Number.isInteger(completed.usage.input_tokens) || completed.usage.input_tokens <= 0 ||
    !Number.isInteger(completed.usage.output_tokens)) throw new Error('Provider token usage is unavailable.');
  return { text: message.item.text, inputTokens: completed.usage.input_tokens,
    outputTokens: completed.usage.output_tokens, cachedInputTokens: completed.usage.cached_input_tokens ?? 0,
    transportToolCallCount: toolEvents.length, durationMs: Date.now() - started };
}

function executionMatches(task, execution) {
  const lines = execution.stdout.split(/\r?\n/u);
  return execution.code === 0 && lines.includes('BENCH_VERIFIED') &&
    lines.includes(`BENCH_A=${task.expectedA}`) && lines.includes(`BENCH_B=${task.expectedB}`);
}

async function verify(task, projectRoot, trialRoot, snapshot, calls, initialFiles) {
  const original = initialFiles['BenchA.pas'];
  const saved = await fs.readFile(path.join(projectRoot, 'BenchA.pas'), 'utf8');
  const unchanged = saved === original;
  if (task.readOnly) {
    const inspected = new Set(calls.filter(call => call.success)
      .flatMap(call => call.filesRead ?? []).map(file => path.basename(file)));
    const allRead = task.contextUnits.every(unit => inspected.has(unit.name));
    let allUnchanged = unchanged;
    for (const unit of task.contextUnits) {
      allUnchanged &&= (await fs.readFile(path.join(projectRoot, unit.name), 'utf8')) === initialFiles[unit.name];
    }
    return { passed: allRead && allUnchanged && /\b218\b/u.test(snapshot.message),
      diskUnchanged: allUnchanged, allRequiredFilesRead: allRead };
  }
  const stage = path.join(trialRoot, 'verification');
  await fs.mkdir(stage, { recursive: true });
  const content = await editorFor(path.join(projectRoot, 'BenchA.pas'));
  const unitA = content.content;
  if (typeof unitA !== 'string') throw new Error('GetEditorContent did not return source content.');
  const sourceValid = (task.name !== 'local-variables' ||
    /\bvar\b[\s\S]*\bbegin\b[\s\S]*\bfor\b/iu.test(unitA)) &&
    (task.name !== 'unicode-preservation' || unitA.includes(task.unicodeMarker)) &&
    (task.name !== 'interface-preservation' || unitA.includes('const StableValue = 123;'));
  const normalize = value => value.replace(/^\ufeff/u, '');
  let savedBuffersMatch = normalize(saved) === normalize(unitA);
  await fs.writeFile(path.join(stage, 'disk-BenchA.pas'), saved);
  await fs.writeFile(path.join(stage, 'BenchA.pas'), '\ufeff' + unitA.replace(/^\ufeff/u, ''));
  if (task.unitB) {
    const other = await editorFor(path.join(projectRoot, 'BenchB.pas'));
    const savedOther = await fs.readFile(path.join(projectRoot, 'BenchB.pas'), 'utf8');
    savedBuffersMatch &&= normalize(savedOther) === normalize(other.content);
    await fs.writeFile(path.join(stage, 'disk-BenchB.pas'), savedOther);
    await fs.writeFile(path.join(stage, 'BenchB.pas'), '\ufeff' + other.content.replace(/^\ufeff/u, ''));
  } else {
    await fs.copyFile(path.join(projectRoot, 'BenchB.pas'), path.join(stage, 'BenchB.pas'));
  }
  for (const unit of fixture(4).contextUnits) {
    await fs.copyFile(path.join(projectRoot, unit.name), path.join(stage, unit.name));
  }
  await fs.writeFile(path.join(stage, 'BenchCase.dpr'), task.program);
  const compiled = await command(compiler, ['-B', '-Q', `-E${stage}`, `-N0${stage}`,
    `-U${stage};${path.join(delphiRoot, 'lib', 'Win32', 'release')}`, path.join(stage, 'BenchCase.dpr')]);
  await fs.writeFile(path.join(stage, 'compiler.log'), compiled.stdout + compiled.stderr);
  if (compiled.code !== 0) return { passed: false, reason: 'verification_compile_failed', diskUnchanged: unchanged };
  const executed = await command(path.join(stage, 'BenchCase.exe'), [], { deadlineMs: 5000 });
  const functional = executionMatches(task, executed);
  let nativeBuildVerified = task.editorOnly;
  if (!task.editorOnly) {
    const builds = calls.filter(call => call.name === 'BuildProject' && call.success);
    const binary = path.join(projectRoot, 'bin', 'Win32', 'Debug', 'BenchCase.exe');
    try {
      const metadata = await fs.stat(binary);
      const firstBuild = Date.parse(builds[0]?.startedAt ?? '');
      if (metadata.mtimeMs >= firstBuild - 2000) {
        const nativeExecution = await command(binary, [], { deadlineMs: 5000 });
        nativeBuildVerified = executionMatches(task, nativeExecution);
        await fs.writeFile(path.join(stage, 'native-build-execution.json'),
          JSON.stringify(nativeExecution, null, 2));
      }
    } catch { nativeBuildVerified = false; }
  }
  const diskBytes = await fs.readFile(path.join(projectRoot, 'BenchA.pas'));
  const encodingPreserved = task.name !== 'unicode-preservation' ||
    diskBytes.subarray(0, 3).equals(Buffer.from([0xef, 0xbb, 0xbf]));
  return { passed: functional && sourceValid && encodingPreserved &&
    (task.editorOnly ? unchanged : savedBuffersMatch && nativeBuildVerified),
    functional, sourceValid, encodingPreserved, savedBuffersMatch, nativeBuildVerified,
    diskUnchanged: unchanged, exitCode: executed.code, verificationCompilePassed: true };
}

async function runTrial(variant, model, taskId, repetition, pairId) {
  const task = fixture(taskId);
  const trialRoot = path.join(output, 'runs', pairId, variant);
  await fs.mkdir(trialRoot, { recursive: true });
  const projectRoot = await setup(task, trialRoot);
  const initialFiles = {};
  for (const name of ['BenchA.pas', 'BenchB.pas', ...fixture(4).contextUnits.map(unit => unit.name)]) {
    initialFiles[name] = await fs.readFile(path.join(projectRoot, name), 'utf8');
  }
  const sessionId = 'b' + randomUUID().replaceAll('-', '').slice(0, 8);
  const stateRoot = path.join(output, 'state', pairId.slice(0, 2) + variant[0]);
  await fs.mkdir(stateRoot, { recursive: true });
  const started = Date.now();
  const metrics = [];
  const decisions = [];
  const calls = [];
  const applied = [];
  const modelPreviews = new Set();
  let snapshot;
  let failure;
  let totals = { inputTokens: 0, outputTokens: 0, cachedInputTokens: 0 };
  const child = spawn(path.join(output, variant, 'RadIA.Benchmark.RealModels.exe'), [],
    { cwd: trialRoot, windowsHide: true,
      env: { ...process.env, PATH: path.join(delphiRoot, 'bin') + path.delimiter + process.env.PATH } });
  const reader = readline.createInterface({ input: child.stdout });
  const done = new Promise(resolve => child.on('close', resolve));
  child.stderr.on('data', () => { /* Native failures are also emitted as structured fatal events. */ });
  child.stdin.write(JSON.stringify({ outputRoot: stateRoot, sessionId, catalog: JSON.stringify(catalog),
    objective: `${task.request}\nProject: ${path.join(projectRoot, 'BenchCase.dproj')}\n` +
      `Unit: ${path.join(projectRoot, 'BenchA.pas')}` +
      (task.unitB ? `\nOther unit: ${path.join(projectRoot, 'BenchB.pas')}` : '') +
      (task.contextUnits.length ? '\nAdditional units to read:\n' + task.contextUnits
        .map(unit => path.join(projectRoot, unit.name)).join('\n') : '') +
      '\nThe supplied project is already open in Delphi. Restrict edits to these units.' }) + '\n');
  const deadline = setTimeout(() => { failure = 'trial_timeout'; child.kill(); }, 600000);
  try {
    for await (const line of reader) {
      const event = JSON.parse(line);
      if (ide.exitCode !== null || ide.signalCode !== null) {
        throw new Error('ide_interrupted: Delphi exited during this trial.');
      }
      if (event.kind === 'metric') metrics.push(JSON.parse(event.payload));
      if (event.kind === 'decision') {
        if (decisions.length >= 24) throw new Error('Decision budget exhausted.');
        const reply = await modelDecision(model, event.prompt);
        totals = { inputTokens: totals.inputTokens + reply.inputTokens,
          outputTokens: totals.outputTokens + reply.outputTokens,
          cachedInputTokens: totals.cachedInputTokens + reply.cachedInputTokens };
        decisions.push({ ...reply, promptHash: hash(event.prompt), promptCharacters: event.prompt.length });
        log(`${pairId} ${variant}: decision ${decisions.length}, ${reply.inputTokens + reply.outputTokens} tokens.`);
        child.stdin.write(JSON.stringify(reply) + '\n');
      }
      if (event.kind === 'tool') {
        const request = JSON.parse(event.request);
        const args = JSON.parse(request.arguments);
        const call = { name: request.name, arguments: args, durationMs: 0, success: false,
          startedAt: new Date().toISOString() };
        const callStart = Date.now();
        try {
          if (!allowed.has(request.name) && !nativeReadOnly.has(request.name)) {
            throw new Error('Tool is outside the benchmark allowlist.');
          }
          if (request.name === 'PreparePatch' && !['BenchA.pas', ...(task.unitB ? ['BenchB.pas'] : [])]
            .includes(path.basename(args.targetFile ?? ''))) throw new Error('Mutation is outside the task files.');
          if (['ApplyPatch', 'ApplyMultiFilePatch', 'RevertMultiFilePatch'].includes(request.name) &&
            !modelPreviews.has(args.previewId)) {
            throw new Error('The preview was not prepared in this trial.');
          }
          if (task.readOnly &&
            ['PreparePatch', 'ApplyPatch', 'PrepareMultiFilePatch', 'ApplyMultiFilePatch',
              'RevertMultiFilePatch', 'SaveActiveFile', 'SaveTaskFiles', 'BuildProject'].includes(request.name)) {
            throw new Error('This objective is read-only.');
          }
          if (task.editorOnly && ['SaveActiveFile', 'SaveTaskFiles', 'BuildProject'].includes(request.name)) {
            throw new Error('The objective prohibits saving to disk; building is not authorized for this task.');
          }
          if (request.name === 'SaveActiveFile') {
            const editor = await native('GetEditorContent');
            if (!path.resolve(editor.fileName ?? '').toLowerCase().startsWith(projectRoot.toLowerCase() + path.sep)) {
              throw new Error('Saving outside the disposable project is prohibited.');
            }
          }
          for (const key of ['path', 'fileName', 'targetFile']) {
            if (typeof args[key] === 'string' && !path.resolve(args[key]).toLowerCase()
              .startsWith(projectRoot.toLowerCase() + path.sep)) {
              throw new Error('Path is outside the disposable project.');
            }
          }
          for (const fileName of args.fileNames ?? []) {
            if (!path.resolve(projectRoot, fileName).toLowerCase().startsWith(projectRoot.toLowerCase() + path.sep)) {
              throw new Error('Grouped read is outside the disposable project.');
            }
            if (request.name === 'SaveTaskFiles' &&
              !['BenchA.pas', ...(task.unitB ? ['BenchB.pas'] : [])].includes(path.basename(fileName))) {
              throw new Error('Grouped save is outside the task files.');
            }
          }
          if (request.name === 'PrepareMultiFilePatch') {
            if (!Array.isArray(args.files) || args.files.length < 1 || args.files.length > 16) {
              throw new Error('Grouped patch requires between 1 and 16 task files.');
            }
            for (const file of args.files) {
              const target = path.resolve(projectRoot, file.targetFile ?? '');
              if (!target.toLowerCase().startsWith(projectRoot.toLowerCase() + path.sep) ||
                !['BenchA.pas', ...(task.unitB ? ['BenchB.pas'] : [])].includes(path.basename(target))) {
                throw new Error('Grouped patch is outside the task files.');
              }
            }
          }
          const value = await native(request.name, args);
          if (['GetEditorContent', 'ReadFile'].includes(request.name)) {
            call.filesRead = (Array.isArray(value.files) ? value.files : [value])
              .filter(file => typeof file.content === 'string' && !file.truncated)
              .map(file => file.fileName ?? file.path ?? args.path).filter(Boolean);
          }
          child.stdin.write(JSON.stringify({ success: true, content: JSON.stringify(value) }) + '\n');
          call.success = true;
          if (['PreparePatch', 'PrepareMultiFilePatch'].includes(request.name)) modelPreviews.add(value.previewId);
          if (['ApplyPatch', 'ApplyMultiFilePatch'].includes(request.name)) {
            applied.push({ previewId: args.previewId, multi: request.name === 'ApplyMultiFilePatch' });
          }
          if (request.name === 'RevertMultiFilePatch') {
            const index = applied.findIndex(item => item.previewId === args.previewId);
            if (index >= 0) applied.splice(index, 1);
          }
        } catch (error) {
          child.stdin.write(JSON.stringify({ success: false, errorCode: error.nativeCode ?? 'benchmark_tool_error',
            error: error.message }) + '\n');
          call.error = error.message;
        }
        call.durationMs = Date.now() - callStart;
        calls.push(call);
      }
      if (event.kind === 'result') { snapshot = JSON.parse(event.snapshot); child.stdin.end(); }
      if (event.kind === 'fatal') throw new Error(event.message);
    }
  } catch (error) { failure = error.message; child.kill(); }
  finally { clearTimeout(deadline); }
  await done;
  const durationMs = Date.now() - started;
  let verification;
  try { verification = await verify(task, projectRoot, trialRoot, snapshot ?? {}, calls, initialFiles); }
  catch (error) { verification = { passed: false, reason: error.message }; }
  const result = { pairId, variant, sourceCommit: variant === 'baseline' ? baseline : candidate,
    model, scenario: task.name, repetition, status: snapshot?.status ?? 'failed', failure,
    concluded: snapshot?.status === 'completed' && verification.passed, verification,
    durationMs, decisionCount: decisions.length, mcpToolCallCount: calls.length,
    toolCallCount: metrics.filter(metric => metric.event === 'agentToolStep').length,
    transportToolCallCount: decisions.reduce((count, decision) => count + decision.transportToolCallCount, 0),
    firstDecisionDurationMilliseconds: decisions[0]?.durationMs ?? null,
    ...totals, totalTokens: totals.inputTokens + totals.outputTokens, decisions, calls, metrics };
  await fs.writeFile(path.join(trialRoot, 'result.json'), JSON.stringify(result, null, 2));
  if (snapshot) await fs.writeFile(path.join(trialRoot, 'snapshot.json'), JSON.stringify(snapshot, null, 2));
  results.push(result);
  await fs.writeFile(path.join(output, pilot ? 'pilot.json' : 'results.json'), JSON.stringify(results, null, 2));
  await writeReport();
  log(`${pairId} ${variant} ${result.status}; verified=${result.concluded}; ` +
    `decisions=${decisions.length}; tools=${calls.length}; tokens=${result.totalTokens}`);
  if (ide.exitCode !== null || ide.signalCode !== null) {
    throw new Error('ide_interrupted: Results preserved; resume after restoring Delphi.');
  }
  for (const patch of applied.reverse()) {
    await native(patch.multi ? 'RevertMultiFilePatch' : 'RevertPatch', { previewId: patch.previewId });
  }
  for (const name of ['BenchA.pas', 'BenchB.pas']) {
    await editorFor(path.join(projectRoot, name));
    await native('SaveActiveFile');
  }
}

async function writeReport() {
  const mean = (rows, key) => rows.length ? rows.reduce((sum, row) => sum + row[key], 0) / rows.length : null;
  const providerFailurePattern = new RegExp([
    '429|Too Many Requests|model_not_found|stream disconnected|error sending request',
    'ECONNRESET|ECONNREFUSED|ENOTFOUND|ETIMEDOUT',
  ].join('|'), 'iu');
  const summarize = rows => {
    const measured = rows.filter(row => row.concluded);
    return {
      samples: rows.length,
      completed: rows.filter(row => row.status === 'completed').length,
      verified: rows.filter(row => row.concluded).length,
      unverifiedCompletions: rows.filter(row => row.status === 'completed' && !row.verification.passed).length,
      providerFailures: rows.filter(row => providerFailurePattern.test(row.failure ?? '')).length,
      reportedTokensAcrossAllAttempts: rows.reduce((sum, row) => sum + row.totalTokens, 0),
      measuredSamples: measured.length,
      decisions: mean(measured, 'decisionCount'), nativeTools: mean(measured, 'toolCallCount'),
      transportTools: mean(measured, 'transportToolCallCount'), inputTokens: mean(measured, 'inputTokens'),
      outputTokens: mean(measured, 'outputTokens'), cachedInputTokens: mean(measured, 'cachedInputTokens'),
      totalTokens: mean(measured, 'totalTokens'), durationMs: mean(measured, 'durationMs'),
    };
  };
  const pairs = [...new Set(results.map(row => row.pairId))].map(pairId => ({
    pairId, baseline: results.find(row => row.pairId === pairId && row.variant === 'baseline'),
    candidate: results.find(row => row.pairId === pairId && row.variant === 'candidate'),
  }));
  const valid = pairs.filter(pair => pair.baseline?.concluded && pair.candidate?.concluded);
  const comparable = Object.fromEntries(['baseline', 'candidate'].map(variant =>
    [variant, summarize(valid.map(pair => pair[variant]))]));
  const deltas = Object.fromEntries(['decisions', 'nativeTools', 'totalTokens', 'durationMs'].map(key => {
    const before = comparable.baseline[key];
    const after = comparable.candidate[key];
    return [key, before > 0 ? 100 * (after - before) / before : null];
  }));
  const groups = [...new Set(results.map(row => `${row.model}/${row.scenario}`))].map(group => ({
    group, ...Object.fromEntries(['baseline', 'candidate'].map(variant => [variant,
      summarize(results.filter(row => `${row.model}/${row.scenario}` === group && row.variant === variant))])),
  }));
  const summary = { generatedAt: new Date().toISOString(), pilot,
    pairedVerifiedSamples: valid.length, comparable, deltaPercentOnVerifiedPairs: deltas, groups,
    note: 'Efficiency comparisons require both runs to conclude and pass independent functional verification. ' +
      'Scenario means use verified runs only. Reported totals across attempts are not complete billing totals; ' +
      'unreported usage on failed requests remains unknown.' };
  await fs.writeFile(path.join(output, 'summary.json'), JSON.stringify(summary, null, 2));
  for (const variant of ['baseline', 'candidate']) {
    const rows = valid.map(pair => pair[variant]);
    const measured = comparable[variant];
    await fs.writeFile(path.join(output, `${variant}-efficiency.json`), JSON.stringify({
      schemaVersion: 2, sample: { pairingKeyHash: hash(valid.map(pair => pair.pairId).join('\n')),
        analyzedRuns: rows.length, responsivenessMeasuredRunCount: rows.length,
        tokenUsageMeasuredRunCount: rows.length },
      metrics: { averageDurationMilliseconds: measured.durationMs, averageDecisionCount: measured.decisions,
        averageToolCallCount: measured.nativeTools, averageTotalTokens: measured.totalTokens,
        averageFirstDecisionDurationMilliseconds: mean(rows, 'firstDecisionDurationMilliseconds') },
    }, null, 2));
  }
  const rows = groups.map(group => `| ${group.group} | ` + ['baseline', 'candidate'].map(variant => {
    const row = group[variant];
    return `${row.verified}/${row.samples}; ${row.decisions?.toFixed(1) ?? '-'}; ` +
      `${row.totalTokens?.toFixed(0) ?? '-'}`;
  }).join(' | ') + ' |');
  await fs.writeFile(path.join(output, 'report.md'), [
    '# Real-model benchmark', '',
    `Baseline: ${baseline}. Candidate: ${candidate}.`, '',
    '| Model / scenario | Before: verified; decisions; tokens | After: verified; decisions; tokens |',
    '| --- | --- | --- |', ...rows, '',
    `Pairs with verified functional completion on both sides: ${valid.length}.`, '',
    'Token counts include the CLI transport. Early failures are not considered savings.',
    'Scenario means include verified runs only; global comparisons require verified paired runs.',
    'Zero reported tokens on failed requests do not prove zero consumption; unavailable usage remains unknown.',
    'See summary.json, manifest.json and individual results for limitations and evidence.',
  ].join('\n') + '\n');
}

async function probeBufferBuild() {
  const task = fixture(1);
  const projectRoot = await setup(task, output);
  const fileName = path.join(projectRoot, 'BenchA.pas');
  const editor = await editorFor(fileName);
  const patch = await native('PreparePatch', { targetFile: fileName, baseRevision: editor.revision,
    originalText: 'Result := MissingBenchmarkValue;', replacementText: 'Result := 42;' });
  let evidence;
  try {
    await native('ApplyPatch', { previewId: patch.previewId });
    const changed = await editorFor(fileName);
    const diskBefore = await fs.readFile(fileName, 'utf8');
    const beforeSave = await native('BuildProject', { mode: 'build', timeoutMs: 120000 });
    await editorFor(fileName);
    await native('SaveActiveFile');
    const diskAfter = await fs.readFile(fileName, 'utf8');
    const afterSave = await native('BuildProject', { mode: 'build', timeoutMs: 120000 });
    evidence = { bufferCorrectBeforeSave: changed.content.includes('Result := 42;'),
      diskOldBeforeSave: diskBefore.includes('MissingBenchmarkValue'),
      diskCorrectAfterSave: diskAfter.includes('Result := 42;'), beforeSave, afterSave };
    evidence.confirmed = evidence.bufferCorrectBeforeSave && evidence.diskOldBeforeSave &&
      evidence.diskCorrectAfterSave && beforeSave.success === false && afterSave.success === true;
    await fs.writeFile(path.join(output, 'save-build-probe.json'), JSON.stringify(evidence, null, 2));
  } finally {
    await native('RevertPatch', { previewId: patch.previewId });
    await editorFor(fileName);
    await native('SaveActiveFile');
  }
  if (!evidence?.confirmed) throw new Error('The save/build hypothesis was not confirmed.');
  log('Confirmed: the corrected buffer builds successfully only after saving the task file.');
}

async function probeFixtures() {
  const observations = [];
  for (const taskId of [0, 2, 1]) {
    const task = fixture(taskId);
    const projectRoot = await setup(task, output);
    const programFile = path.join(projectRoot, 'BenchCase.dpr');
    const disk = await fs.readFile(programFile, 'utf8');
    const normalize = value => value.replace(/^\ufeff/u, '').replace(/\r\n/gu, '\n');
    let matches = normalize(disk) === normalize(task.program);
    for (const [name, expected] of [['BenchA.pas', task.unitA], ['BenchB.pas', task.unitB || task.fallbackB]]) {
      const fileName = path.join(projectRoot, name);
      const editor = await editorFor(fileName);
      const saved = await fs.readFile(fileName, 'utf8');
      matches &&= normalize(editor.content) === normalize(expected) && normalize(saved) === normalize(expected);
    }
    observations.push({ scenario: task.name, programSynchronized: matches });
    if (!matches) throw new Error(`Fixture program differs from the scenario: ${task.name}`);
  }
  await fs.writeFile(path.join(output, 'fixture-probe.json'), JSON.stringify(observations, null, 2));
  log('Confirmed: scenario transitions synchronize both units and the actual project program.');
}

async function probeBatchPersistence() {
  const task = fixture(2);
  const projectRoot = await setup(task, output);
  const targets = ['BenchA.pas', 'BenchB.pas'].map(name => path.join(projectRoot, name));
  const initial = await Promise.all(targets.map(file => fs.readFile(file, 'utf8')));
  const activeBefore = (await native('GetEditorContent')).fileName;
  const openBefore = await native('ListOpenFiles');
  const initiallyClosedTarget = !openBefore.items.some(file =>
    path.resolve(file).toLowerCase() === targets[1].toLowerCase());
  if (!initiallyClosedTarget) throw new Error('The batch probe requires a closed second task file.');
  const buffers = await native('GetEditorContent', { fileNames: targets });
  const prepared = await native('PrepareMultiFilePatch', { files: buffers.files.map((file, index) => ({
    targetFile: file.fileName, baseRevision: file.revision,
    proposedContent: file.content.replace('Result := 0;', `Result := ${index ? 29 : 17};`),
  })) });
  try {
    const applied = await native('ApplyMultiFilePatch', { previewId: prepared.previewId });
    const afterApply = await Promise.all(targets.map(file => fs.readFile(file, 'utf8')));
    const diskUnchangedUntilSave = afterApply.every((content, index) => content === initial[index]);
    const saved = await native('SaveTaskFiles', { fileNames: targets,
      expectedRevisions: applied.files.map(file => file.proposedRevision) });
    const activeAfter = (await native('GetEditorContent')).fileName;
    const build = await native('BuildProject', { mode: 'build', timeoutMs: 120000 });
    const executed = await command(path.join(projectRoot, 'bin', 'Win32', 'Debug', 'BenchCase.exe'), [],
      { deadlineMs: 5000 });
    const evidence = { openBefore, initiallyClosedTarget, diskUnchangedUntilSave, saved, build,
      activeEditorPreserved: activeBefore === activeAfter,
      nativeExecutionPassed: executionMatches(task, executed) };
    await fs.writeFile(path.join(output, 'batch-persistence-probe.json'), JSON.stringify(evidence, null, 2));
    if (!diskUnchangedUntilSave || !saved.saved || !evidence.activeEditorPreserved ||
      !evidence.nativeExecutionPassed) throw new Error('Native batch persistence probe failed.');
    log('Verified: closed-file edits stay in buffers; grouped save persists both without changing the active editor.');
  } finally {
    await native('RevertMultiFilePatch', { previewId: prepared.previewId });
    for (const target of targets) { await editorFor(target); await native('SaveActiveFile'); }
  }
}

async function probeDesigner() {
  const projectRoot = path.join(output, 'designer', 'project');
  const preview = await native('PreviewProjectTemplate', {
    projectName: 'BenchDesigner', template: 'vcl', delphiVersion: '37.0', platforms: ['Win32'],
    authorizedRoot: output, destinationPath: projectRoot,
  });
  await native('CreateProjectFromTemplate', { previewId: preview.previewId });
  await native('OpenCreatedProject', { previewId: preview.previewId });
  const formEntry = (await fs.readdir(projectRoot)).find(name => name.toLowerCase().endsWith('.dfm'));
  if (!formEntry) throw new Error('The VCL fixture did not create a form resource.');
  await native('NavigateToFile', { fileName: path.join(projectRoot, formEntry.replace(/\.dfm$/iu, '.pas')) });
  let form;
  for (let attempt = 0; attempt < 40; attempt++) {
    form = await native('GetActiveForm');
    if (form.available) break;
    await delay(250);
  }
  const targets = [form.unitFileName, form.formFileName];
  if (!form.available || targets.some(file => typeof file !== 'string' ||
    !path.resolve(file).toLowerCase().startsWith(projectRoot.toLowerCase() + path.sep))) {
    throw new Error('The disposable project did not expose its own live Form Designer.');
  }
  const diskBefore = await Promise.all(targets.map(file => fs.readFile(file)));
  const editor = await editorFor(form.unitFileName);
  const changed = editor.content.replace(/\bimplementation\b/iu,
    'function RadIAProbeValue: Integer;\r\n\r\nimplementation')
    .replace(/end\.\s*$/iu, 'function RadIAProbeValue: Integer;\r\nbegin\r\n' +
      '  Result := 55;\r\nend;\r\n\r\nend.\r\n');
  const patch = await native('PreparePatch', { targetFile: form.unitFileName, baseRevision: editor.revision,
    originalText: editor.content, replacementText: changed });
  const property = await native('PrepareComponentProperty', {
    componentName: form.name, propertyName: 'Caption', value: 'RadIA in-memory Designer probe',
  });
  let patchApplied = false;
  let propertyApplied = false;
  try {
    await native('ApplyPatch', { previewId: patch.previewId });
    patchApplied = true;
    await native('ApplyComponentProperty', { previewId: property.previewId });
    propertyApplied = true;
    const observed = await native('PrepareComponentProperty', {
      componentName: form.name, propertyName: 'Caption', value: property.originalValue,
    });
    const current = await editorFor(form.unitFileName);
    const diskAfter = await Promise.all(targets.map(file => fs.readFile(file)));
    const diskUnchanged = diskAfter.every((bytes, index) => bytes.equals(diskBefore[index]));
    const propertyChanged = observed.originalValue === 'RadIA in-memory Designer probe';
    const pascalChanged = current.content.includes('function RadIAProbeValue: Integer;');
    const stage = path.join(output, 'designer', 'verification');
    await fs.mkdir(stage, { recursive: true });
    await fs.writeFile(path.join(stage, path.basename(form.unitFileName)), '\ufeff' + current.content, 'utf8');
    await fs.writeFile(path.join(stage, path.basename(form.formFileName)), diskBefore[1]);
    const program = `program DesignerProbe;\n{$APPTYPE CONSOLE}\nuses ${editor.unitName} in ` +
      `'${path.basename(form.unitFileName)}';\nbegin\nWriteln(${editor.unitName}.RadIAProbeValue);\nend.\n`;
    const programPath = path.join(stage, 'DesignerProbe.dpr');
    await fs.writeFile(programPath, program, 'utf8');
    const compiled = await command(compiler, ['-B', '-Q', `-E${stage}`, `-N0${stage}`,
      `-U${stage};${path.join(delphiRoot, 'lib', 'Win32', 'release')}`, programPath]);
    await fs.writeFile(path.join(stage, 'compiler.log'), compiled.stdout + compiled.stderr);
    const executed = compiled.code === 0 ? await command(path.join(stage, 'DesignerProbe.exe'), [],
      { deadlineMs: 10000 }) : null;
    const executionPassed = executed?.code === 0 && executed.stdout.trim() === '55';
    await fs.writeFile(path.join(output, 'designer-probe.json'), JSON.stringify({
      targets, diskUnchanged, propertyChanged, pascalChanged, executionPassed,
      propertyPreview: property, observedProperty: observed, verificationOutput: executed?.stdout ?? '',
      scopeNote: 'Pascal compiled in an independent copy with the original DFM; live Caption verified separately. ' +
        'No task file was saved and no IDE project build was invoked.',
    }, null, 2));
    if (!diskUnchanged || !propertyChanged || !pascalChanged || !executionPassed) {
      throw new Error('Native in-memory PAS/DFM probe failed.');
    }
    log('Verified: Pascal and live Designer edits coexist in memory without changing either task file on disk.');
  } finally {
    if (propertyApplied) await native('RevertComponentProperty', { previewId: property.previewId });
    if (patchApplied) await native('RevertPatch', { previewId: patch.previewId });
  }
}

async function validateFixtureCompilation() {
  const observations = [];
  for (let taskId = 0; taskId < 8; taskId++) {
    const task = fixture(taskId);
    if (task.program !== fixture(0).program) throw new Error('Fixture program must remain fixed.');
    const stage = path.join(output, 'fixture-compilation', task.name);
    await fs.mkdir(stage, { recursive: true });
    const files = { 'BenchCase.dpr': task.program, 'BenchA.pas': task.unitA,
      'BenchB.pas': task.unitB || task.fallbackB };
    for (const unit of fixture(4).contextUnits) files[unit.name] = unit.content;
    for (const [name, content] of Object.entries(files)) {
      await fs.writeFile(path.join(stage, name), '\ufeff' + content, 'utf8');
    }
    const compiled = await command(compiler, ['-B', '-Q', `-E${stage}`, `-N0${stage}`,
      `-U${stage};${path.join(delphiRoot, 'lib', 'Win32', 'release')}`, path.join(stage, 'BenchCase.dpr')]);
    await fs.writeFile(path.join(stage, 'compiler.log'), compiled.stdout + compiled.stderr);
    const expectedFailure = task.name === 'compiler-error';
    const passed = expectedFailure ? compiled.code !== 0 &&
      (compiled.stdout + compiled.stderr).includes('MissingBenchmarkValue') : compiled.code === 0;
    observations.push({ scenario: task.name, expectedCompilerFailure: expectedFailure, passed });
    if (!passed) throw new Error(`Fixture compilation precondition failed: ${task.name}`);
    log(`Fixture compilation verified: ${task.name}.`);
  }
  await fs.writeFile(path.join(output, 'fixture-compilation.json'), JSON.stringify(observations, null, 2));
}

if (reportOnly) {
  await writeReport();
  log(`Rebuilt reports for ${results.length} retained trials without model or IDE calls.`);
  process.exit(0);
}

if (process.argv.includes('--validate-fixtures')) {
  await validateFixtureCompilation();
  process.exit(0);
}

try {
  await buildHarnesses();
  await startIDE();
  if (designerProbe) {
    await probeDesigner();
  } else if (batchPersistenceProbe) {
    await probeBatchPersistence();
  } else if (fixtureProbe) {
    await probeFixtures();
  } else if (saveBuildProbe) {
    await probeBufferBuild();
  } else {
    let pair = 0;
    for (const model of models) for (const taskId of tasks) for (let repeat = 0; repeat < repetitions; repeat++) {
      const pairId = `${String(++pair).padStart(2, '0')}-${model}-${fixture(taskId).name}-${repeat + 1}`;
      for (const variant of pair % 2 ? ['baseline', 'candidate'] : ['candidate', 'baseline']) {
        if (!variants.includes(variant)) continue;
        if (results.some(row => row.pairId === pairId && row.variant === variant)) continue;
        await runTrial(variant, model, taskId, repeat + 1, pairId);
      }
    }
    log(`Finished ${results.length} real-model trials.`);
  }
} catch (error) {
  log(`Benchmark stopped: ${error.message}`);
  process.exitCode = 1;
} finally {
  if (ide) {
    const close = await command('powershell.exe', ['-NoProfile', '-Command',
      `$p=Get-Process -Id ${ide.pid} -ErrorAction SilentlyContinue; if($p){[void]$p.CloseMainWindow()}`]);
    if (close.code !== 0) log('Could not request normal IDE shutdown.');
    await delay(10000);
    if (ide.exitCode === null) {
      ide.kill();
      log('Closed the disposable benchmark IDE after the normal shutdown grace period.');
    }
  }
}
