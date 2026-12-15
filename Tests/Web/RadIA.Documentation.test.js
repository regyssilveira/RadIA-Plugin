const assert = require('node:assert/strict');
const childProcess = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');

const repositoryRoot = path.resolve('.');
test('dock identity recovery and real validation are documented in both languages', () => {
  for (const suffix of ['', '.pt-BR']) {
    const guide = fs.readFileSync(`docs/guides/user_guide_chat_sessions${suffix}.md`, 'utf8');
    const reference = fs.readFileSync(`docs/reference/settings_reference${suffix}.md`, 'utf8');
    const matrix = fs.readFileSync(`docs/development/usage_test_matrix${suffix}.md`, 'utf8');
    for (const text of [guide, reference]) {
      assert.match(text, /recreates|recria/u);
      assert.match(text, /no additional|sem configuração/u);
    }
    assert.match(matrix, /RadIA.Tests.DockWindowIdentity/u);
    assert.match(matrix, /ExpectDockHidden/u);
    assert.match(matrix, /caption|título/u);
  }
});
test('web accessibility and clipboard recovery are explained in both user references', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/user_guide_chat_sessions', 'reference/settings_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      assert.match(content, /reduced.motion|movimento reduzido/u);
      assert.match(content, /Windows/u);
      assert.match(content, /manually|manualmente/u);
      assert.match(content, /inline/u);
      assert.match(content, /screen readers|leitores de tela/u);
    }
  }
});
test('Codex cancellation documents process ownership, late output and recovery limits', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/cli_executors', 'reference/settings_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      assert.match(content, /process tree|árvore de processos/u);
      assert.match(content, /late|tardias|tardio/u);
      assert.match(content, /not\s+reported|never\s+reported|não informado|não informou/u);
      assert.match(content, /not undone|does not undo|não\s+são desfeitas|nem desfaz/u);
    }
    const guide = fs.readFileSync(`docs/guides/user_guide_agentic_tools${suffix}.md`, 'utf8');
    assert.match(guide, /Cancel/u);
    assert.match(guide, /pending previews|prévias pendentes/u);
  }
});
const documentationRoot = path.join(repositoryRoot, 'docs');

function markdownFiles(directory) {
  return fs.readdirSync(directory, { withFileTypes: true }).flatMap(entry => {
    const entryPath = path.join(directory, entry.name);
    if (entry.isDirectory()) {
      return markdownFiles(entryPath);
    }
    return entry.isFile() && entry.name.endsWith('.md') ? [entryPath] : [];
  });
}

function documentationPath(...segments) {
  const direct = path.join(documentationRoot, ...segments);
  if (fs.existsSync(direct) || segments.length !== 1) {
    return direct;
  }
  const expectedName = segments[0];
  const matches = [];
  const visit = directory => {
    fs.readdirSync(directory, { withFileTypes: true }).forEach(entry => {
      const entryPath = path.join(directory, entry.name);
      if (entry.isDirectory()) {
        visit(entryPath);
      } else if (entry.isFile() && entry.name === expectedName) {
        matches.push(entryPath);
      }
    });
  };
  visit(documentationRoot);
  assert.ok(matches.length <= 1, `Ambiguous documentation file: ${expectedName}`);
  return matches[0] || direct;
}

function headingSlug(heading) {
  return heading
    .trim()
    .toLowerCase()
    .replace(/<[^>]+>/gu, '')
    .replace(/[`*_~]/gu, '')
    .replace(/[^\p{L}\p{N}\s-]/gu, '')
    .replace(/\s+/gu, '-');
}

function markdownAnchors(fileName) {
  return new Set(
    fs.readFileSync(fileName, 'utf8')
      .split(/\r?\n/gu)
      .filter(line => /^#{1,6} /u.test(line))
      .map(line => headingSlug(line.replace(/^#{1,6} /u, '')))
  );
}

const files = [
  path.join(repositoryRoot, 'README.pt-BR.md'),
  path.join(repositoryRoot, 'README.md'),
  ...markdownFiles(documentationRoot)
];
const mojibakePattern = /[\u00c3\u00c2\ufffd]|\u00e2[\u0080-\u00bf]/u;
const markdownLinkPattern = /!?\[[^\]]*\]\((?<target>[^)]+)\)/gu;
const packageVersion = JSON.parse(
  fs.readFileSync(path.join(repositoryRoot, 'package.json'), 'utf8')
).version;

test('documentation has no common mojibake markers', () => {
  files.forEach(fileName => {
    const content = fs.readFileSync(fileName, 'utf8');
    assert.doesNotMatch(content, mojibakePattern, path.relative(repositoryRoot, fileName));
  });
});

test('documentation local links resolve to existing paths', () => {
  files.forEach(fileName => {
    const content = fs.readFileSync(fileName, 'utf8');
    for (const match of content.matchAll(markdownLinkPattern)) {
      let target = match.groups.target.trim();
      if (target.startsWith('<') && target.endsWith('>')) {
        target = target.slice(1, -1);
      }
      const [targetPath, fragment = ''] = target.split('#', 2);
      if (/^[a-z][a-z0-9+.-]*:/iu.test(targetPath)) {
        continue;
      }
      const resolved = targetPath
        ? path.resolve(path.dirname(fileName), decodeURIComponent(targetPath))
        : fileName;
      assert.ok(
        fs.existsSync(resolved),
        `${path.relative(repositoryRoot, fileName)} references missing path: ${targetPath}`
      );
      if (fragment && resolved.endsWith('.md')) {
        assert.ok(
          markdownAnchors(resolved).has(decodeURIComponent(fragment).toLowerCase()),
          `${path.relative(repositoryRoot, fileName)} references missing anchor: ${target}`
        );
      }
    }
  });
});

test('tracked documentation has complete Portuguese and English pairs', () => {
  for (const fileName of markdownFiles(documentationRoot)) {
    const counterpart = fileName.endsWith('.pt-BR.md')
      ? fileName.replace(/\.pt-BR\.md$/u, '.md')
      : fileName.replace(/\.md$/u, '.pt-BR.md');
    assert.ok(fs.existsSync(counterpart), `${fileName} is missing ${counterpart}`);
  }
});

test('English documentation links to English counterparts when available', () => {
  const intentionalPortugueseLinks = new Set([
    'README.md->README.pt-BR.md',
    'rtk_execution_plan.md->rtk_execution_plan.pt-BR.md'
  ]);
  const englishFiles = [path.join(repositoryRoot, 'README.md'), ...markdownFiles(documentationRoot)
    .filter(fileName => !fileName.endsWith('.pt-BR.md'))];
  for (const fileName of englishFiles) {
    const content = fs.readFileSync(fileName, 'utf8');
    for (const match of content.matchAll(markdownLinkPattern)) {
      const target = match.groups.target.trim().replace(/^<|>$/gu, '').split('#', 1)[0];
      if (!target.endsWith('.pt-BR.md') || /^[a-z][a-z0-9+.-]*:/iu.test(target)) continue;
      const relativeSource = path.relative(documentationRoot, fileName).replaceAll('..\\', '');
      const key = `${relativeSource}->${target}`.replaceAll('\\', '/');
      assert.ok(intentionalPortugueseLinks.has(key), `${key} should use its English counterpart`);
    }
  }
});

test('every built-in tool has an operational description and activation guidance', () => {
  const manifestPath = documentationPath('runtime_tools.json');
  const referencePath = documentationPath('internal_tools_reference.pt-BR.md');
  const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
  const reference = fs.readFileSync(referencePath, 'utf8');
  const documentedTools = new Map();
  const toolRowPattern = /^\| `([^`]+)` \| ([^|]+) \| ([^|]+) \|$/gmu;

  for (const match of reference.matchAll(toolRowPattern)) {
    documentedTools.set(match[1], {
      purpose: match[2].trim(),
      activation: match[3].trim()
    });
  }

  const registeredTools = manifest.groups.flatMap(group => group.tools);
  assert.equal(new Set(registeredTools).size, registeredTools.length);
  assert.ok(registeredTools.length > 0);
  assert.equal(documentedTools.size, registeredTools.length);
  registeredTools.forEach(toolName => {
    const documentation = documentedTools.get(toolName);
    assert.ok(documentation, `Missing operational documentation for ${toolName}`);
    assert.ok(documentation.purpose.length >= 20, `Purpose is too short for ${toolName}`);
    assert.ok(documentation.activation.length >= 20, `Activation guidance is too short for ${toolName}`);
  });
});

test('generated runtime tool catalogs describe every tool in both languages', () => {
  const manifest = JSON.parse(
    fs.readFileSync(documentationPath('runtime_tools.json'), 'utf8')
  );
  const toolNames = manifest.groups.flatMap(group => group.tools);
  const catalogs = [
    {
      path: documentationPath('runtime_tool_catalog.pt-BR.md'),
      header: '| Ferramenta | O que faz | Unit de origem |',
      forbiddenHeading: '# RadIA built-in tool catalog'
    },
    {
      path: documentationPath('runtime_tool_catalog.md'),
      header: '| Tool | Purpose | Source unit |',
      forbiddenHeading: '# Catálogo de ferramentas internas do RadIA'
    }
  ];

  catalogs.forEach(catalog => {
    const content = fs.readFileSync(catalog.path, 'utf8');
    assert.match(content, new RegExp(catalog.header.replaceAll('|', '\\|'), 'u'));
    assert.doesNotMatch(content, new RegExp(catalog.forbiddenHeading, 'u'));
    toolNames.forEach(toolName => {
      const rowPattern = new RegExp(
        '^\\| `' + toolName + '` \\| [^|]{20,} \\| `[^`]+` \\|$',
        'mu'
      );
      assert.match(content, rowPattern, `${path.basename(catalog.path)}: ${toolName}`);
    });
  });
});

test('diagnostic commands are discoverable and clearly separated', () => {
  const commands = fs.readFileSync(
    documentationPath('slash_commands.pt-BR.md'),
    'utf8'
  );
  const hub = fs.readFileSync(documentationPath('README.pt-BR.md'), 'utf8');
  const englishHub = fs.readFileSync(
    documentationPath('README.md'),
    'utf8'
  );

  assert.match(commands, /## Qual diagnóstico usar/u);
  assert.match(commands, /`\/doctor`/u);
  assert.match(commands, /`\/status`/u);
  assert.match(commands, /`\/health`/u);
  assert.match(commands, /`\/tools`/u);
  assert.match(commands, /credenciais nunca são incluídas/u);
  assert.match(hub, /slash_commands\.pt-BR\.md#qual-diagnóstico-usar/u);
  assert.match(
    englishHub,
    /slash_commands\.md#which-diagnostic-command-to-use/u
  );
});

test('tracked documentation uses portable repository-relative links', () => {
  files.forEach(fileName => {
    const content = fs.readFileSync(fileName, 'utf8');
    assert.doesNotMatch(
      content,
      /\]\(file:\/\/\//iu,
      `${path.relative(repositoryRoot, fileName)} contains a machine-specific file URI`
    );
  });
});

test('tracked textual documentation contains no competitor product references', () => {
  const trackedMarkdown = childProcess.execFileSync(
    'git',
    ['ls-files', 'README.pt-BR.md', 'README.md', 'docs/*.md', 'docs/**/*.md'],
    { cwd: repositoryRoot, encoding: 'utf8' }
  ).trim().split(/\r?\n/u).filter(Boolean).filter(fileName => (
    fs.existsSync(path.join(repositoryRoot, fileName))
  ));
  const forbiddenProducts = /aefos|(^|[^\p{L}\p{N}_])kai([^\p{L}\p{N}_]|$)/iu;

  trackedMarkdown.forEach(fileName => {
    const content = fs.readFileSync(path.join(repositoryRoot, fileName), 'utf8');
    assert.doesNotMatch(content, forbiddenProducts, fileName);
  });
});

test('every native slash command is explained in both command guides', () => {
  const portuguese = fs.readFileSync(documentationPath('slash_commands.pt-BR.md'), 'utf8');
  const english = fs.readFileSync(documentationPath('slash_commands.md'), 'utf8');
  const nativeCommands = [
    '/agent', '/agent run', '/agent plan', '/agent replay', '/agent pause', '/agent resume',
    '/agent cancel', '/agent history', '/help', '/terminal', '/settings', '/extensions',
    '/health', '/doctor', '/status', '/tools', '/revoke-tools', '/cli session', '/cli new',
    '/context', '/context new', '/context detach', '/context switch', '/scope', '/tool',
    '/extensions reload', '/journey', '/journey cancel'
  ];

  nativeCommands.forEach(command => {
    const escapedCommand = command.replaceAll(/[.*+?^${}()|[\]\\]/gu, '\\$&');
    const pattern = new RegExp('`' + escapedCommand + '(?:[ `])', 'u');
    assert.match(portuguese, pattern, `slash_commands.pt-BR.md: ${command}`);
    assert.match(english, pattern, `slash_commands.md: ${command}`);
  });
});

test('scoped execution settings document precedence, safety, UI, and recovery', () => {
  const portuguese = fs.readFileSync(
    documentationPath('hierarchical_settings.pt-BR.md'),
    'utf8'
  );
  const english = fs.readFileSync(
    documentationPath('hierarchical_settings.md'),
    'utf8'
  );
  const commands = fs.readFileSync(
    documentationPath('slash_commands.pt-BR.md'),
    'utf8'
  );
  const hub = fs.readFileSync(documentationPath('README.pt-BR.md'), 'utf8');

  assert.match(portuguese, /próxima solicitação;[\s\S]*sessão de chat atual;[\s\S]*projeto ativo/u);
  assert.match(portuguese, /Settings > Scope/u);
  assert.match(portuguese, /Restore all inheritance/u);
  assert.match(portuguese, /Export\s+scope\.\.\./u);
  assert.match(portuguese, /A exportação nunca é automática/u);
  assert.match(portuguese, /%APPDATA%\\RadIA\\settings\\scopes/u);
  assert.match(portuguese, /não o sobrescreve/u);
  assert.match(portuguese, /Credenciais, tokens e segredos não podem ser substituídos/u);
  assert.match(english, /Next-request overrides remain only in memory/u);
  assert.match(commands, /`\/scope <nível> inherit <campo>`/u);
  assert.match(commands, /`\/status settings`/u);
  assert.match(hub, /hierarchical_settings\.pt-BR\.md/u);
});

test('inline completion documents dedicated FIM, fallback, and diagnostics', () => {
  const portuguese = fs.readFileSync(
    documentationPath('inline_completion.pt-BR.md'),
    'utf8'
  );
  const english = fs.readFileSync(
    documentationPath('inline_completion.md'),
    'utf8'
  );
  [portuguese, english].forEach(document => {
    assert.match(document, /Ollama/u);
    assert.match(document, /LM Studio/u);
    assert.match(document, /api\/generate/u);
    assert.match(document, /v1\/completions/u);
    assert.match(document, /Show Inline Completion Route Status/u);
    assert.match(document, /Show Semantic Editor Context/u);
    assert.match(document, /fallback/iu);
    assert.match(document, /lat[eê]ncia|latency/iu);
    assert.match(document, /completionNext/u);
    assert.match(document, /completionPrevious/u);
    assert.match(document, /painel de alternativas|alternatives panel/iu);
    assert.match(document, /arquivo, linha e coluna|file, line, and column/iu);
    assert.match(document, /idle event|evento de idle/iu);
    assert.match(document, /cursor.*obsoleto|cursor.*stale/iu);
  });
});

test('inline completion smoke proves acceptance, one undo, and clean rejection', () => {
  const smoke = fs.readFileSync(
    path.join(repositoryRoot, 'scripts', 'Test-RadIA.IDESmoke.ps1'),
    'utf8'
  );
  const consolidator = fs.readFileSync(
    path.join(repositoryRoot, 'scripts', 'New-RadIA.InlineCompletionEvidence.ps1'),
    'utf8'
  );
  const requiredFields = [
    'InlineCompletionPreviewClean',
    'InlineCompletionAccepted',
    'InlineCompletionSingleUndo',
    'InlineCompletionUndoRestored',
    'InlineCompletionRejectedClean',
    'InlineCompletionAlternativesPainted',
    'InlineCompletionAlternativeCount'
  ];
  requiredFields.forEach(field => {
    assert.ok(smoke.includes(field), `IDE smoke is missing ${field}`);
    assert.ok(consolidator.includes(field), `Evidence gate is missing ${field}`);
  });
  assert.match(smoke, /singleUndo=True/u);
  assert.doesNotMatch(smoke, /InlineCompletionSuggestionContent/u);
});

test('block review documents every decision surface and real gutter evidence', () => {
  const portuguese = fs.readFileSync(
    documentationPath('block_reviews.pt-BR.md'),
    'utf8'
  );
  const english = fs.readFileSync(
    documentationPath('block_reviews.md'),
    'utf8'
  );
  const smoke = fs.readFileSync(
    path.join(repositoryRoot, 'scripts', 'Test-RadIA.IDESmoke.ps1'),
    'utf8'
  );
  const actions = [
    'reviewAccept', 'reviewReject', 'reviewNext', 'reviewPrevious',
    'reviewEdit', 'reviewExplain', 'reviewApply', 'reviewClear'
  ];
  actions.forEach(action => {
    assert.ok(portuguese.includes(action), `Portuguese guide is missing ${action}`);
    assert.ok(english.includes(action), `English guide is missing ${action}`);
  });
  ['PreparePatch', 'PrepareMultiFilePatch', 'ListBlockReviews',
    'DecideBlockReview', 'ApplyBlockReviews', 'ClearBlockReviews'].forEach(tool => {
    assert.ok(portuguese.includes(tool), `Portuguese guide is missing ${tool}`);
    assert.ok(english.includes(tool), `English guide is missing ${tool}`);
  });
  assert.match(portuguese, /gutter/u);
  assert.match(portuguese, /hash da revisão-base/u);
  assert.match(english, /base-revision hash/u);
  assert.ok(smoke.includes('BlockReviewPublished'));
  assert.ok(smoke.includes('BlockReviewGutterPainted'));
  assert.ok(smoke.includes('BlockReviewKeyboardAccepted'));
  assert.ok(smoke.includes('BlockReviewMouseRejected'));
});

test('primary documentation entry points expose task-oriented navigation', () => {
  const rootReadme = fs.readFileSync(path.join(repositoryRoot, 'README.pt-BR.md'), 'utf8');
  const documentationHub = fs.readFileSync(documentationPath('README.pt-BR.md'), 'utf8');

  assert.match(rootReadme, /docs\/README\.pt-BR\.md/u);
  ['## Usar o RadIA', '## Consultar', '## Desenvolver e contribuir'].forEach(heading => {
    assert.ok(documentationHub.includes(heading), heading);
  });
  assert.ok(documentationHub.includes('project/README.pt-BR.md'));
});

test('every operational guide is reachable from a documentation hub', () => {
  const tracked = childProcess.execFileSync(
    'git',
    ['ls-files', 'docs/*.md', 'docs/**/*.md'],
    { cwd: repositoryRoot, encoding: 'utf8' }
  ).trim().split(/\r?\n/u).filter(Boolean).map(fileName => fileName.replaceAll('\\', '/'))
    .filter(fileName => fs.existsSync(path.join(repositoryRoot, fileName)));
  const trackedSet = new Set(tracked);
  const linksByFile = new Map();
  const historicalName = /(?:^docs\/development\/adr\/|roadmap|backlog|migration|strategy)/iu;

  tracked.forEach(fileName => {
    const links = [];
    const content = fs.readFileSync(path.join(repositoryRoot, fileName), 'utf8');
    for (const match of content.matchAll(markdownLinkPattern)) {
      const target = match.groups.target.trim().replace(/^<|>$/gu, '').split('#', 1)[0];
      if (!target || /^[a-z][a-z0-9+.-]*:/iu.test(target)) continue;
      const resolved = path.relative(
        repositoryRoot,
        path.resolve(repositoryRoot, path.dirname(fileName), decodeURIComponent(target))
      ).replaceAll('\\', '/');
      if (trackedSet.has(resolved)) links.push(resolved);
    }
    linksByFile.set(fileName, links);
  });

  const reachable = new Set();
  const pending = ['docs/README.pt-BR.md', 'docs/README.md'];
  while (pending.length > 0) {
    const fileName = pending.shift();
    if (reachable.has(fileName)) continue;
    reachable.add(fileName);
    (linksByFile.get(fileName) || []).forEach(link => pending.push(link));
  }

  const unreachableOperational = tracked.filter(fileName =>
    !reachable.has(fileName) && !historicalName.test(fileName)
  );
  assert.deepEqual(unreachableOperational, []);
});

test('leadership closure gate requires current integrated runtime evidence', () => {
  const gate = fs.readFileSync(
    path.join(repositoryRoot, 'scripts', 'New-RadIA.LeadershipClosureEvidence.ps1'),
    'utf8'
  );
  [
    'continuousDelphiJourney',
    'cyclesRequested',
    'InlineCompletionAccepted',
    'BlockReviewGutterPainted',
    'AgentRuntimePersisted',
    'DescendantCount',
    'realServerMatrixPassed',
    'sourceCommit',
    'productVersion'
  ].forEach(requirement => {
    assert.ok(gate.includes(requirement), `Closure gate is missing ${requirement}`);
  });
  assert.doesNotMatch(gate, /DescendantCount -eq 0/u);
});

test('user-facing documentation is not organized by release', () => {
  const hubs = [
    documentationPath('README.pt-BR.md'),
    documentationPath('README.md')
  ];
  hubs.forEach(fileName => {
    const content = fs.readFileSync(fileName, 'utf8');
    assert.doesNotMatch(content, /release_notes_|release_audit_|smoke_evidence_/u);
  });
});

test('tracked docs exclude release history and operational evidence', () => {
  const tracked = childProcess.execFileSync(
    'git',
    ['ls-files', 'docs'],
    { cwd: repositoryRoot, encoding: 'utf8' }
  ).trim().split(/\r?\n/u).filter(Boolean);
  const operationalName = new RegExp(
    '(?:release_(?:notes|audit|evidence)|smoke_evidence|' +
      'quality_evidence|_goal\\.|_plan\\.|_m\\d+\\.)',
    'iu'
  );

  tracked.forEach(fileName => {
    assert.doesNotMatch(fileName, operationalName, fileName);
    const relative = path.relative(documentationRoot, path.join(repositoryRoot, fileName));
    if (!relative.includes(path.sep) && fileName.endsWith('.md')) {
      assert.match(fileName, /docs\/README(?:\.pt-BR)?\.md$/u, fileName);
    }
  });

  const rootFiles = fs.readdirSync(documentationRoot, { withFileTypes: true })
    .filter(entry => entry.isFile())
    .map(entry => entry.name)
    .sort();
  assert.deepEqual(rootFiles, ['README.md', 'README.pt-BR.md']);

  markdownFiles(documentationRoot).forEach(fileName => {
    assert.doesNotMatch(
      path.basename(fileName),
      operationalName,
      path.relative(repositoryRoot, fileName)
    );
  });
});

test('operational release guides do not pin obsolete artifact names', () => {
  const operationalGuides = [
    documentationPath('install_config.pt-BR.md'),
    documentationPath('visual_installer.pt-BR.md'),
    documentationPath('install_config.md'),
    documentationPath('visual_installer.md')
  ];

  operationalGuides.forEach(fileName => {
    const content = fs.readFileSync(fileName, 'utf8');
    assert.doesNotMatch(
      content,
      /RadIA-v2\.0\.0-(?:Setup|Delphi)/u,
      path.relative(repositoryRoot, fileName)
    );
  });
});

test('end-user installation guidance prioritizes the visual installer', () => {
  const portugueseGuide = fs.readFileSync(
    documentationPath('install_config.pt-BR.md'),
    'utf8'
  );
  const englishGuide = fs.readFileSync(
    documentationPath('install_config.md'),
    'utf8'
  );

  assert.match(portugueseGuide, /RadIA-v<versão>-Setup\.exe/u);
  assert.match(englishGuide, /RadIA-v<version>-Setup\.exe/u);
  assert.match(portugueseGuide, /contribuidores/u);
  assert.match(englishGuide, /contributors/u);
  assert.doesNotMatch(portugueseGuide, /Instalação Automatizada \(PowerShell\) - Recomendada/u);
  assert.doesNotMatch(englishGuide, /Automated Installation \(PowerShell\) - Recommended/u);
  assert.doesNotMatch(portugueseGuide, /Use sempre o ZIP correspondente/u);
  assert.doesNotMatch(englishGuide, /installer bundled in the release ZIP/u);
});

test('documentation hubs expose the settings map and security guidance', () => {
  const portugueseHub = fs.readFileSync(documentationPath('README.pt-BR.md'), 'utf8');
  const englishHub = fs.readFileSync(documentationPath('README.md'), 'utf8');
  const portugueseManual = fs.readFileSync(documentationPath('user_manual.pt-BR.md'), 'utf8');
  const englishManual = fs.readFileSync(documentationPath('user_manual.md'), 'utf8');
  const settings = [
    'Providers',
    'System',
    'Templates',
    'General / Logs',
    'Security & Consent',
    'Knowledge & Embeddings',
    'Editor Assistance',
    'CLI & MCP',
    'Memory Diagnostics'
  ];

  assert.match(portugueseHub, /user_manual\.pt-BR\.md#24-mapa-das-configurações/u);
  assert.match(englishHub, /user_manual\.md#21-settings-map/u);
  settings.forEach(setting => {
    assert.ok(portugueseManual.includes(setting), `Portuguese manual is missing ${setting}`);
    assert.ok(englishManual.includes(setting), `English manual is missing ${setting}`);
  });
  assert.match(portugueseManual, /tool_security_model\.pt-BR\.md/u);
  assert.match(englishManual, /tool_security_model\.md/u);
});

test('current release gates use the generated catalog size', () => {
  const manifest = JSON.parse(
    fs.readFileSync(documentationPath('runtime_tools.json'), 'utf8')
  );
  const toolCount = manifest.groups.flatMap(group => group.tools).length;
  const portuguese = fs.readFileSync(documentationPath('release_process.pt-BR.md'), 'utf8');
  const english = fs.readFileSync(documentationPath('release_process.md'), 'utf8');
  const currentDocuments = [
    'capabilities.pt-BR.md',
    'capabilities.md',
    'internal_tools_reference.pt-BR.md',
    'internal_tools_reference.md',
    'terminal.pt-BR.md',
    'terminal.md',
    'user_manual.pt-BR.md',
    'user_manual.md'
  ];

  assert.match(portuguese, /Update-RadIA\.RuntimeToolCatalog\.ps1/u);
  assert.match(english, /Update-RadIA\.RuntimeToolCatalog\.ps1/u);
  assert.doesNotMatch(portuguese, /catálogo histórico|evidência_\d/u);
  assert.doesNotMatch(english, /historical \d+-tool catalog|evidence_\d/u);
  currentDocuments.forEach(documentName => {
    const content = fs.readFileSync(documentationPath(documentName), 'utf8');
    assert.match(
      content,
      new RegExp(`${toolCount}[\\w\\s-]{0,30}(?:ferramentas|tools)`, 'u'),
      documentName
    );
  });
});

test('release documents bounded, targeted, and regression gates', () => {
  const portuguese = fs.readFileSync(documentationPath('release_process.pt-BR.md'), 'utf8');
  const english = fs.readFileSync(documentationPath('release_process.md'), 'utf8');
  const usageMatrix = fs.readFileSync(documentationPath('usage_test_matrix.pt-BR.md'), 'utf8');
  const releaseRunner = fs.readFileSync(
    path.join(repositoryRoot, 'scripts', 'Test-RadIA.ReleaseUsage.ps1'),
    'utf8'
  );

  assert.match(portuguese, /certificação `regression`/u);
  assert.match(english, /`regression` certification/u);
  assert.match(usageMatrix, /Todos os 49 fluxos/u);
  assert.match(usageMatrix, /-Profile targeted/u);
  assert.match(usageMatrix, /-Profile regression/u);
  assert.match(releaseRunner, /build\.ps1[\s\S]*-Test/u);
  assert.match(releaseRunner, /Test-RadIA\.GeneratedProjects\.ps1/u);
  assert.match(releaseRunner, /Test-RadIA\.UsageMatrix\.ps1/u);
  assert.match(releaseRunner, /-Profile "startup"/u);
  assert.match(releaseRunner, /-Profile "release"/u);
});

test('release metadata and operational protocols follow the package version', () => {
  const escapedVersion = packageVersion.replaceAll('.', '\\.');
  const project = fs.readFileSync(path.join(repositoryRoot, 'RadIA.dproj'), 'utf8');
  const mcpPortuguese = fs.readFileSync(
    documentationPath('mcp_integration_guide.pt-BR.md'),
    'utf8'
  );
  const mcpEnglish = fs.readFileSync(
    documentationPath('mcp_integration_guide.md'),
    'utf8'
  );
  const sonarProject = fs.readFileSync(
    path.join(repositoryRoot, 'sonar-project.properties'),
    'utf8'
  );
  const manualEnglish = fs.readFileSync(
    documentationPath('user_manual.md'),
    'utf8'
  );
  const installerPortuguese = fs.readFileSync(
    documentationPath('visual_installer.pt-BR.md'),
    'utf8'
  );
  const installerEnglish = fs.readFileSync(
    documentationPath('visual_installer.md'),
    'utf8'
  );
  const releasePortuguese = fs.readFileSync(
    documentationPath('release_process.pt-BR.md'),
    'utf8'
  );
  const releaseEnglish = fs.readFileSync(
    documentationPath('release_process.md'),
    'utf8'
  );

  assert.doesNotMatch(project, /FileVersion=2\.2\.1\.0/u);
  assert.match(project, new RegExp(`FileVersion=${escapedVersion}\\.0`, 'u'));
  assert.match(project, new RegExp(`ProductVersion=${escapedVersion}\\.0`, 'u'));
  [mcpPortuguese, mcpEnglish].forEach(document => {
    assert.match(document, new RegExp(`initialize[^\\n]+${escapedVersion}`, 'u'));
  });
  assert.match(manualEnglish, new RegExp(`Rad IA Chat v${escapedVersion}`, 'u'));
  [installerPortuguese, installerEnglish].forEach(document => {
    assert.doesNotMatch(document, /RadIA 2\.8\.0/u);
  });
  assert.match(installerPortuguese, /não é disparado por/u);
  assert.match(installerEnglish, /is not triggered/u);
  assert.doesNotMatch(releasePortuguese, /atualização automática pelo canal estável/u);
  assert.doesNotMatch(releaseEnglish, /automatic update through the stable channel/u);
  assert.match(sonarProject, new RegExp(`sonar\\.projectVersion=${escapedVersion}`, 'u'));
});

test('current entry points use the generated tool count and complete task navigation', () => {
  const manifest = JSON.parse(
    fs.readFileSync(documentationPath('runtime_tools.json'), 'utf8')
  );
  const toolCount = manifest.groups.flatMap(group => group.tools).length;
  const portugueseReadme = fs.readFileSync(path.join(repositoryRoot, 'README.pt-BR.md'), 'utf8');
  const englishReadme = fs.readFileSync(path.join(repositoryRoot, 'README.md'), 'utf8');
  const portugueseHub = fs.readFileSync(documentationPath('README.pt-BR.md'), 'utf8');
  const englishHub = fs.readFileSync(documentationPath('README.md'), 'utf8');

  assert.ok(portugueseReadme.includes(`Catálogo das ${toolCount} ferramentas`));
  assert.ok(englishReadme.includes(`${toolCount}-tool runtime catalog`));
  [portugueseHub, englishHub].forEach(hub => {
    ['terminal', 'git_workflow', 'internal_tools_reference', 'settings_reference']
      .forEach(target => assert.ok(hub.includes(target), `Documentation hub is missing ${target}`));
  });

  const evidenceScripts = fs.readdirSync(path.join(repositoryRoot, 'scripts'))
    .filter(fileName => /^New-RadIA\..*Evidence\.ps1$/u.test(fileName));
  evidenceScripts.forEach(fileName => {
    const script = fs.readFileSync(path.join(repositoryRoot, 'scripts', fileName), 'utf8');
    const configuredCount = script.match(/\$RequiredToolCount\s*=\s*(\d+)/u);
    if (configuredCount) {
      assert.equal(
        Number(configuredCount[1]),
        toolCount,
        `${fileName} uses a stale required tool count`
      );
    }
  });
});

test('documented model fallbacks stay synchronized with source constants', () => {
  const modelTypes = fs.readFileSync(
    path.join(repositoryRoot, 'Source', 'Core', 'RadIA.Core.Types.pas'),
    'utf8'
  );
  const portuguese = fs.readFileSync(documentationPath('settings_reference.pt-BR.md'), 'utf8');
  const english = fs.readFileSync(documentationPath('settings_reference.md'), 'utf8');
  const fallbackModels = [...modelTypes.matchAll(/MODEL_[A-Z0-9_]+\s*=\s*'([^']+)'/gu)]
    .map(match => match[1]);

  assert.ok(fallbackModels.length >= 20);
  fallbackModels.forEach(model => {
    assert.ok(portuguese.includes('`' + model + '`'), `Portuguese fallbacks are missing ${model}`);
    assert.ok(english.includes('`' + model + '`'), `English fallbacks are missing ${model}`);
  });
});

test('feature catalog exposes every current experience-expansion milestone', () => {
  const portuguese = fs.readFileSync(documentationPath('features.pt-BR.md'), 'utf8');
  const english = fs.readFileSync(documentationPath('features.md'), 'utf8');
  const portugueseFeatures = [
    'Fila de Continuações', 'Alternativas de Ghost Text', 'Recursos Declarativos Empacotados',
    'Captura Visual Runtime', 'Consentimento Central entre Superfícies', 'Terminal Unicode e TUI'
  ];
  const englishFeatures = [
    'Follow-up Queue', 'Ghost Text Alternatives', 'Packaged Declarative Resources',
    'Runtime Visual Capture', 'Central Cross-surface Consent', 'Unicode and TUI Terminal'
  ];

  portugueseFeatures.forEach(feature => assert.ok(portuguese.includes(feature), feature));
  englishFeatures.forEach(feature => assert.ok(english.includes(feature), feature));
});

test('current backlog contains only open work', () => {
  const portuguese = fs.readFileSync(documentationPath('backlog.pt-BR.md'), 'utf8');
  const english = fs.readFileSync(documentationPath('backlog.md'), 'utf8');
  assert.doesNotMatch(portuguese, /\| Integrar o índice semântico \|/u);
  assert.doesNotMatch(english, /\| Integrate the semantic index \|/u);
  assert.doesNotMatch(portuguese, /\| Completar membros ausentes \|/u);
  assert.doesNotMatch(english, /\| Complete missing members \|/u);
  assert.ok(portuguese.includes('somente trabalho aberto'));
  assert.match(english, /This file contains open work only/u);
  assert.doesNotMatch(portuguese, /\| Concluído \|/u);
  assert.doesNotMatch(english, /\| Complete(?:d)? \|/u);
  assert.doesNotMatch(portuguese, /\| Parser estrutural \|/u);
  assert.doesNotMatch(english, /\| Structural parser \|/u);
  assert.doesNotMatch(portuguese, /Registro hist/u);
  assert.doesNotMatch(english, /Version History|Historical execution/u);
});

test('revalidated backlog items cannot disappear during documentation cleanup', () => {
  const portuguese = fs.readFileSync(documentationPath('backlog.pt-BR.md'), 'utf8');
  const english = fs.readFileSync(documentationPath('backlog.md'), 'utf8');
  const portugueseFeatures = fs.readFileSync(documentationPath('features.pt-BR.md'), 'utf8');
  const englishFeatures = fs.readFileSync(documentationPath('features.md'), 'utf8');
  const portuguesePolicy = fs.readFileSync(documentationPath('documentation_policy.pt-BR.md'), 'utf8');
  const englishPolicy = fs.readFileSync(documentationPath('documentation_policy.md'), 'utf8');
  const portugueseItems = [
    'Revisão automática ao salvar',
    'Clean Uses',
    'Gerador de mocks',
    'Trace multiarquivo e importadores MadExcept/EurekaLog',
    'Retrofit OpenAPI/Swagger',
    'Adoção de DEXT e decomposição de forms',
    'Painel de gerenciamento do cache',
    'Assistente de threads e PPL',
    'Geração de `API.md`'
  ];
  const englishItems = [
    'Automatic review on save',
    'Clean Uses',
    'Mock generator',
    'Cross-unit traces and MadExcept/EurekaLog importers',
    'OpenAPI/Swagger retrofit',
    'DEXT adoption and form decomposition',
    'Cache management panel',
    'Thread and PPL assistant',
    '`API.md` generation'
  ];

  portugueseItems.forEach(item => {
    assert.ok(portuguese.includes(item) || portugueseFeatures.includes(item), item);
  });
  englishItems.forEach(item => {
    assert.ok(english.includes(item) || englishFeatures.includes(item), item);
  });
  assert.match(portuguesePolicy, /Uma pendência registrada não pode simplesmente desaparecer/u);
  assert.match(englishPolicy, /A recorded pending item cannot simply disappear/u);
});

test('safe productivity goal separates preview from consented mutation', () => {
  const portugueseGoal = fs.readFileSync(
    path.join(repositoryRoot, '.planning', 'safe_productivity_tools_goal.md'),
    'utf8'
  );
  const englishGoal = fs.readFileSync(
    path.join(repositoryRoot, '.planning', 'safe_productivity_tools_goal.en.md'),
    'utf8'
  );
  const requiredPortugueseContracts = [
    'Nenhuma etapa sobrescreve arquivos existentes por padrão',
    'Geração e aplicação são operações separadas',
    'registro opcional',
    'sem qualquer mutação anterior ao'
  ];
  const requiredEnglishContracts = [
    'No step overwrites existing files by default',
    'Generation and application are separate operations',
    'optional registration',
    'without any mutation before consent'
  ];

  requiredPortugueseContracts.forEach(contract => {
    assert.ok(portugueseGoal.includes(contract), contract);
  });
  requiredEnglishContracts.forEach(contract => {
    assert.ok(englishGoal.includes(contract), contract);
  });
});

test('semantic consumers share the index and keep bounded fallbacks', () => {
  const coreCompletion = fs.readFileSync(
    path.join(repositoryRoot, 'Source', 'Core', 'RadIA.Core.InlineCompletion.pas'),
    'utf8'
  );
  const otaCompletion = fs.readFileSync(
    path.join(repositoryRoot, 'Source', 'Integration', 'RadIA.OTA.InlineCompletion.pas'),
    'utf8'
  );
  const navigation = fs.readFileSync(
    path.join(repositoryRoot, 'Source', 'Integration', 'RadIA.OTA.IDENavigation.pas'),
    'utf8'
  );
  const dfmAudit = fs.readFileSync(
    path.join(repositoryRoot, 'Source', 'Core', 'RadIA.Core.DfmPasAudit.pas'),
    'utf8'
  );
  const inlineGuide = fs.readFileSync(documentationPath('inline_completion.pt-BR.md'), 'utf8');
  const dfmGuide = fs.readFileSync(documentationPath('dfm_pas_audit.pt-BR.md'), 'utf8');

  assert.match(coreCompletion, /TRadIAInlineSemanticContextEnricher\.Enrich/u);
  assert.doesNotMatch(otaCompletion, /IRadIASemanticQueryService/u);
  assert.match(navigation, /TryNavigateToIndexedSymbol/u);
  assert.match(dfmAudit, /FindResolvedMembers/u);
  assert.match(inlineGuide, /worker de completion[\s\S]*não ocorre durante a captura OTA/u);
  assert.match(dfmGuide, /uma única consulta ao índice semântico/u);
});

test('declarative extensions document packaged resources end to end', () => {
  const portuguese = fs.readFileSync(
    documentationPath('declarative_extensions.pt-BR.md'),
    'utf8'
  );
  const english = fs.readFileSync(
    documentationPath('declarative_extensions.md'),
    'utf8'
  );
  const catalogPortuguese = fs.readFileSync(
    documentationPath('extension_catalog.pt-BR.md'),
    'utf8'
  );
  const catalogEnglish = fs.readFileSync(
    documentationPath('extension_catalog.md'),
    'utf8'
  );
  const packager = fs.readFileSync(
    path.join(repositoryRoot, 'scripts', 'New-RadIA.DeclarativeExtensionPackage.ps1'),
    'utf8'
  );
  const requiredTerms = [
    'schema 6', 'contentFile', 'Resources folder', 'references/',
    'templates/', 'knowledge/', 'assets/', '128', '16 MiB', 'rollback'
  ];

  requiredTerms.forEach(term => {
    assert.ok(portuguese.includes(term), `Portuguese extension guide is missing ${term}`);
    assert.ok(english.includes(term), `English extension guide is missing ${term}`);
  });
  assert.ok(packager.includes('[string]$ResourcesPath'));
  assert.ok(packager.includes('$packageSchemaVersion = if ($hasResources) { 3 } else { 1 }'));
  [catalogPortuguese, catalogEnglish].forEach(document => {
    assert.match(document, /20 MiB/u);
    assert.match(document, /v2[^\n]+v3|version 2 or 3/iu);
  });
});

test('runtime guide separates structured evidence from consented visual capture', () => {
  const portuguese = fs.readFileSync(
    documentationPath('runtime_debug_automation.pt-BR.md'),
    'utf8'
  );
  const english = fs.readFileSync(
    documentationPath('runtime_debug_automation.md'),
    'utf8'
  );
  [portuguese, english].forEach(document => {
    assert.match(document, /CaptureRuntimeEvidence/u);
    assert.match(document, /2 MiB/u);
    assert.match(document, /8 MiB/u);
    assert.match(document, /dez minutos|ten minutes/iu);
    assert.match(document, /CaptureRuntimeVisual/u);
    assert.match(document, /consentimento|consent/iu);
    assert.match(document, /antes e depois|before and after/iu);
  });
});

test('central consent is documented and wired consistently across surfaces', () => {
  const securityPortuguese = fs.readFileSync(
    documentationPath('tool_security_model.pt-BR.md'),
    'utf8'
  );
  const securityEnglish = fs.readFileSync(
    documentationPath('tool_security_model.md'),
    'utf8'
  );
  const consentSource = fs.readFileSync(
    path.join(repositoryRoot, 'Source', 'Integration', 'RadIA.OTA.Consent.pas'),
    'utf8'
  );
  const terminalSource = fs.readFileSync(
    path.join(repositoryRoot, 'Source', 'UI', 'RadIA.UI.TerminalFrame.pas'),
    'utf8'
  );
  [securityPortuguese, securityEnglish].forEach(document => {
    assert.match(document, /chat[\s\S]+MCP[\s\S]+terminal/iu);
    assert.match(document, /ConsentEveryTime/u);
    assert.match(document, /sanitiz|redact/iu);
    assert.match(document, /fila|queue/iu);
  });
  assert.match(consentSource, /FConsentGate/u);
  assert.match(consentSource, /TRadIAConsentPresentation\.Build/u);
  assert.match(consentSource, /FAllowOnceButton\.Hint/u);
  assert.match(terminalSource, /'terminal',\s+LSessionId,\s+LProjectId/um);
});

test('every visible settings group has a detailed central reference', () => {
  const portugueseReference = fs.readFileSync(
    documentationPath('settings_reference.pt-BR.md'),
    'utf8'
  );
  const englishReference = fs.readFileSync(
    documentationPath('settings_reference.md'),
    'utf8'
  );
  const visibleOptions = [
    'API Key',
    'Temperature',
    'Max Output Tokens',
    'Timeout',
    'Auto (Smart Parameters)',
    'Inject Delphi version',
    'Prefer concise AI responses',
    'Enable logging',
    'Log Folder Path',
    'Max Log File Size',
    'Enable local token quota',
    'Consent dialog timeout',
    'Show tool arguments',
    'Revoke session permissions',
    'Enable local semantic project knowledge',
    'remote embedding provider',
    'ghost text (inline completion)',
    'RadIA shortcut profile',
    'Chat executor',
    'CLI client',
    'CLI executable override',
    'Diagnose',
    'Install/Update channel',
    'MCP client configuration',
    'RadIA MCP bridge',
    'Connect / Repair',
    'Test Handshake',
    'FastMM5 root',
    'System Prompt',
    'Slash Command',
    'Restore Defaults'
  ];

  visibleOptions.forEach(option => {
    assert.ok(portugueseReference.includes(option), `Portuguese reference is missing ${option}`);
    assert.ok(englishReference.includes(option), `English reference is missing ${option}`);
  });
  assert.match(portugueseReference, /Quando alterar|Quando usar/u);
  assert.match(portugueseReference, /Efeito e cuidados/u);
  assert.match(englishReference, /When to use/u);
  assert.match(englishReference, /Effect and care/u);
});

test('CLI and MCP guidance covers every recovery outcome', () => {
  const portugueseReference = fs.readFileSync(
    documentationPath('settings_reference.pt-BR.md'),
    'utf8'
  );
  const englishReference = fs.readFileSync(
    documentationPath('settings_reference.md'),
    'utf8'
  );
  const portugueseScenarios = [
    'Tudo já configurado',
    'CLI ausente',
    'Node.js/npm ausente',
    'Usuário recusa',
    'Instalação falha',
    'Instalação manual',
    'Configuração MCP inválida',
    'Primeiro MCP'
  ];
  const englishScenarios = [
    'Everything is configured',
    'CLI is missing',
    'Node.js/npm is missing',
    'User declines',
    'Installation fails',
    'Manual installation',
    'MCP configuration is invalid',
    'First MCP setup'
  ];

  portugueseScenarios.forEach(scenario => assert.ok(portugueseReference.includes(scenario)));
  englishScenarios.forEach(scenario => assert.ok(englishReference.includes(scenario)));
  assert.match(portugueseReference, /não é necessário reiniciar o Delphi/u);
  assert.match(englishReference, /does not need a restart/u);
});

test('documentation maintenance is an explicit project rule', () => {
  const agentRules = fs.readFileSync(path.join(repositoryRoot, 'AGENTS.md'), 'utf8');
  const portuguesePolicy = fs.readFileSync(
    documentationPath('documentation_policy.pt-BR.md'),
    'utf8'
  );
  const englishPolicy = fs.readFileSync(
    documentationPath('documentation_policy.md'),
    'utf8'
  );
  const portugueseHub = fs.readFileSync(documentationPath('README.pt-BR.md'), 'utf8');
  const englishHub = fs.readFileSync(documentationPath('README.md'), 'utf8');

  assert.match(agentRules, /Documentation is part of the product/u);
  assert.match(portuguesePolicy, /Toda mudança que adicione, remova, renomeie/u);
  assert.match(portuguesePolicy, /Afirmações sobre o comportamento atual devem ser verificadas/u);
  assert.match(englishPolicy, /Claims about current behavior must be verified/u);
  assert.match(portugueseHub, /settings_reference\.pt-BR\.md/u);
  assert.match(englishHub, /settings_reference\.md/u);
});

test('agent result compaction documents preservation and fallback', () => {
  const portuguese = fs.readFileSync(
    documentationPath('agent_result_compaction.pt-BR.md'),
    'utf8'
  );
  const english = fs.readFileSync(
    documentationPath('agent_result_compaction.md'),
    'utf8'
  );

  assert.match(portuguese, /resultado\s+integral/u);
  assert.match(portuguese, /fallback automático/u);
  assert.match(english, /complete result/u);
  assert.match(english, /falls\s+back to the original JSON/u);
});

test('terminal documentation defines Unicode, reflow, and TUI behavior', () => {
  const portuguese = fs.readFileSync(documentationPath('terminal.pt-BR.md'), 'utf8');
  const english = fs.readFileSync(documentationPath('terminal.md'), 'utf8');
  const manual = fs.readFileSync(documentationPath('user_manual.md'), 'utf8');
  const capabilities = fs.readFileSync(documentationPath('capabilities.md'), 'utf8');

  ['UTF-8', 'CJK', 'emoji', 'reflow', 'ICH', 'DCH', 'ECH']
    .forEach(term => assert.ok(portuguese.includes(term), `terminal.pt-BR.md is missing ${term}`));
  ['streaming decoding', 'combining marks', 'reflow', 'TUI']
    .forEach(term => assert.ok(english.includes(term), `terminal.md is missing ${term}`));
  assert.match(manual, /terminal reference/u);
  assert.match(capabilities, /CJK, emoji and combining-character widths/u);
});

test('terminal documentation defines direct input, drop, paste, and private metrics', () => {
  const portuguese = fs.readFileSync(documentationPath('terminal.pt-BR.md'), 'utf8');
  const english = fs.readFileSync(documentationPath('terminal.md'), 'utf8');

  ['Direct input', 'drag and drop', 'Ctrl+V', '10 MB', 'nunca fazem parte']
    .forEach(term => assert.ok(portuguese.includes(term), `terminal.pt-BR.md is missing ${term}`));
  ['Direct input', 'drag and drop', 'Ctrl+V', '10 MB', 'never included']
    .forEach(term => assert.ok(english.includes(term), `terminal.md is missing ${term}`));
});

test('semantic intelligence is public, reachable, and explicit about its boundaries', () => {
  const portuguese = fs.readFileSync(
    documentationPath('semantic_intelligence.pt-BR.md'),
    'utf8'
  );
  const english = fs.readFileSync(
    documentationPath('semantic_intelligence.md'),
    'utf8'
  );
  const portugueseHub = fs.readFileSync(documentationPath('README.pt-BR.md'), 'utf8');
  const englishHub = fs.readFileSync(documentationPath('README.md'), 'utf8');
  const portugueseCapabilities = fs.readFileSync(
    documentationPath('capabilities.pt-BR.md'),
    'utf8'
  );
  const englishCapabilities = fs.readFileSync(
    documentationPath('capabilities.md'),
    'utf8'
  );

  [
    'GetSemanticContext',
    'FindSymbolReferences',
    'GetTypeHierarchy',
    'PrepareMissingMembers',
    'NavigateToFile',
    'circuit breaker',
    'test:semantic-corpus:12',
    'test:semantic-completion:13'
  ].forEach(term => {
    assert.ok(portuguese.includes(term), `Portuguese semantic reference is missing ${term}`);
    assert.ok(english.includes(term), `English semantic reference is missing ${term}`);
  });
  assert.match(portuguese, /não estende\s+nem substitui a lista visual do CodeInsight/u);
  assert.match(english, /does not extend\s+or replace the CodeInsight visual list/u);
  assert.match(portuguese, /não mede a latência ponta a ponta da UI/u);
  assert.match(english, /does not measure end-to-end UI/u);
  assert.match(portuguese, /fontes RTL\/VCL/u);
  assert.match(english, /RTL\/VCL sources/u);
  assert.match(portuguese, /%APPDATA%\\RadIA\\Semantic/u);
  assert.match(english, /%APPDATA%\\RadIA\\Semantic/u);
  assert.match(portuguese, /esquema do cache/u);
  assert.match(english, /cache schema/u);
  assert.match(portugueseHub, /semantic_intelligence\.pt-BR\.md/u);
  assert.match(englishHub, /semantic_intelligence\.md/u);
  assert.match(portugueseCapabilities, /semantic_intelligence\.pt-BR\.md/u);
  assert.match(englishCapabilities, /semantic_intelligence\.md/u);
});

test('approved operational knowledge is bounded, redacted, reviewable, and project scoped', () => {
  const source = fs.readFileSync(
    path.join(repositoryRoot, 'Source', 'Core', 'RadIA.Core.KnowledgeHistory.pas'),
    'utf8'
  );
  const portuguese = fs.readFileSync(
    documentationPath('user_guide_project_knowledge.pt-BR.md'),
    'utf8'
  );
  const english = fs.readFileSync(
    documentationPath('user_guide_project_knowledge.md'),
    'utf8'
  );

  assert.match(source, /MAX_APPROVED_HISTORY_DOCUMENTS = 50/u);
  assert.match(source, /MAX_APPROVED_HISTORY_AGE_DAYS = 30/u);
  assert.match(source, /MAX_APPROVED_HISTORY_OBJECTIVE_CHARACTERS = 500/u);
  assert.match(source, /FRedactor\.Redact\(AObjective\)/u);
  assert.match(source, /THashSHA2\.GetHashString\(ASessionId\)/u);
  [portuguese, english].forEach(document => {
    assert.match(document, /SearchProjectKnowledge/u);
    assert.match(document, /GetKnowledgeDocument/u);
    assert.match(document, /ClearProjectKnowledge/u);
  });
  assert.match(portuguese, /outro projeto nunca/u);
  assert.match(english, /other-project runs never/u);
});

test('chat documentation explains the bounded follow-up queue', () => {
  const portuguese = fs.readFileSync(
    documentationPath('user_guide_chat_sessions.pt-BR.md'),
    'utf8'
  );
  const english = fs.readFileSync(
    documentationPath('user_guide_chat_sessions.md'),
    'utf8'
  );

  assert.match(portuguese, /até cinco mensagens/u);
  assert.match(portuguese, /não entra no histórico antes do envio/u);
  assert.match(english, /up to five messages/u);
  assert.match(english, /does not enter history before sending/u);
});

test('source installation distinguishes build, test, and IDE registration', () => {
  const portugueseReadme = fs.readFileSync(path.join(repositoryRoot, 'README.pt-BR.md'), 'utf8');
  const englishReadme = fs.readFileSync(path.join(repositoryRoot, 'README.md'), 'utf8');
  const portugueseGuide = fs.readFileSync(
    documentationPath('install_config.pt-BR.md'),
    'utf8'
  );
  const englishGuide = fs.readFileSync(
    documentationPath('install_config.md'),
    'utf8'
  );

  [portugueseReadme, portugueseGuide].forEach(document => {
    assert.match(document, /"23\.0" -Release -Install/u);
    assert.match(document, /"37\.0" -Release -Install/u);
    assert.match(document, /"37\.0" -IDE64 -Release -Install/u);
    assert.match(document, /instala[\s\S]{0,100}sem\s+`-Install`/u);
  });
  [englishReadme, englishGuide].forEach(document => {
    assert.match(document, /"23\.0" -Release -Install/u);
    assert.match(document, /"37\.0" -Release -Install/u);
    assert.match(document, /"37\.0" -IDE64 -Release -Install/u);
    assert.match(document, /does not install[\s\S]{0,100}without\s+`-Install`/u);
  });
});

test('source installation deploys extension tooling and preserves shared Web assets', () => {
  const buildScript = fs.readFileSync(path.join(repositoryRoot, 'build.ps1'), 'utf8');

  assert.match(buildScript, /New-RadIA\.DeclarativeExtensionPackage\.ps1/u);
  assert.match(buildScript, /\$targetExtensionPackager/u);
  assert.match(buildScript, /\$win32Package/u);
  assert.match(buildScript, /\$win64Package/u);
});

test('planning and update documentation follow the new separation', () => {
  const portugueseHub = fs.readFileSync(documentationPath('README.pt-BR.md'), 'utf8');
  const englishHub = fs.readFileSync(documentationPath('README.md'), 'utf8');
  const portugueseProjectHub = fs.readFileSync(documentationPath('project', 'README.pt-BR.md'), 'utf8');
  const englishProjectHub = fs.readFileSync(
    documentationPath('project', 'README.md'),
    'utf8'
  );
  const portugueseBacklog = fs.readFileSync(documentationPath('backlog.pt-BR.md'), 'utf8');
  const englishBacklog = fs.readFileSync(documentationPath('backlog.md'), 'utf8');
  const releaseWorkflow = fs.readFileSync(
    path.join(repositoryRoot, '.github', 'workflows', 'release.yml'),
    'utf8'
  );

  assert.ok(portugueseHub.includes('organizados por tarefa'));
  assert.match(englishHub, /organized by task,[\s\S]*not by release/u);
  assert.doesNotMatch(portugueseBacklog, /\.planning\//u);
  assert.doesNotMatch(englishBacklog, /\.planning\//u);
  assert.match(portugueseBacklog, /Não há itens abertos no ciclo atual/u);
  assert.match(englishBacklog, /There are no open items in the current cycle/u);
  assert.match(portugueseBacklog, /Nenhuma release[\s\S]*autorização\s+explícita/u);
  assert.match(englishBacklog, /No release[\s\S]*explicitly\s+authorizes/u);
  assert.match(portugueseHub, /Não há goal de execução ativo/u);
  assert.match(englishHub, /There is no active execution goal/u);
  assert.match(portugueseProjectHub, /Não há goal de execução ativo/u);
  assert.match(englishProjectHub, /There is no active execution goal/u);
  assert.doesNotMatch(portugueseBacklog, /^\s*- \[ \]/mu);
  assert.doesNotMatch(englishBacklog, /^\s*- \[ \]/mu);
  assert.match(portugueseBacklog, /fora do escopo repositório público ou marketplace/u);
  assert.match(englishBacklog, /public extension repository or marketplace[\s\S]*remain out of scope/u);
  assert.doesNotMatch(releaseWorkflow, /Output\\Distribution\\stable\.json/u);
});

test('agent evidence reuse and completion recovery are documented in both languages', () => {
  const english = fs.readFileSync(documentationPath('guides', 'agent_result_compaction.md'), 'utf8');
  const portuguese = fs.readFileSync(documentationPath('guides', 'agent_result_compaction.pt-BR.md'), 'utf8');
  assert.match(english, /32 references to successful evidence/u);
  assert.match(english, /--report-only/u);
  assert.match(portuguese, /--report-only/u);
  assert.match(english, /unavailable usage remains unknown/u);
  assert.match(portuguese, /consumo não informado permanece desconhecido/u);
  assert.match(english, /without compiler diagnostics\s+or a build unless explicitly requested/u);
  assert.match(portuguese, /sem diagnósticos do\s+compilador ou build, salvo pedido explícito/u);
  assert.match(portuguese, /32 referências a evidências bem-sucedidas/u);
  assert.match(english, /every distinct prepared change/u);
  assert.match(portuguese, /Cada alteração distinta preparada/u);
  assert.match(english, /Equivalent previews count once only after a successful/u);
  assert.match(portuguese, /Prévias equivalentes contam uma\s+única vez somente após uma aplicação bem-sucedida/u);
});

test('agent metrics documentation describes safe logging and unknown usage', () => {
  const source = fs.readFileSync(
    path.join(repositoryRoot, 'Source', 'Core', 'RadIA.Core.AgentProvider.pas'),
    'utf8'
  );
  const runtimeSource = fs.readFileSync(
    path.join(repositoryRoot, 'Source', 'Core', 'RadIA.Core.AgentRuntime.pas'),
    'utf8'
  );
  const efficiencyScript = fs.readFileSync(
    path.join(repositoryRoot, 'scripts', 'Measure-RadIA.AgentEfficiency.ps1'),
    'utf8'
  );
  const efficiencyGate = fs.readFileSync(
    path.join(repositoryRoot, 'scripts', 'Test-RadIA.AgentEfficiencyGate.ps1'),
    'utf8'
  );
  const portugueseReference = fs.readFileSync(
    documentationPath('reference', 'settings_reference.pt-BR.md'),
    'utf8'
  );
  const englishReference = fs.readFileSync(
    documentationPath('reference', 'settings_reference.md'),
    'utf8'
  );
  const portugueseManual = fs.readFileSync(
    documentationPath('guides', 'user_manual.pt-BR.md'),
    'utf8'
  );
  const englishManual = fs.readFileSync(
    documentationPath('guides', 'user_manual.md'),
    'utf8'
  );
  const portugueseCompactionGuide = fs.readFileSync(
    documentationPath('guides', 'agent_result_compaction.pt-BR.md'),
    'utf8'
  );
  const englishCompactionGuide = fs.readFileSync(
    documentationPath('guides', 'agent_result_compaction.md'),
    'utf8'
  );

  assert.match(source, /AgentMetrics/u);
  assert.match(source, /RemovePair\('version'\)/u);
  assert.match(source, /if not APlanApproved then/u);
  assert.match(source, /executionContract\.requireTests/u);
  assert.match(runtimeSource, /agentRunSummary/u);
  assert.match(runtimeSource, /stopReason/u);
  assert.match(runtimeSource, /repeatedDecisionCount/u);
  assert.match(runtimeSource, /firstDecisionDurationMilliseconds/u);
  assert.match(efficiencyScript, /Get-RadIALatestRunSummaries/u);
  assert.match(efficiencyScript, /toolCallSuppressionPercent/u);
  assert.match(efficiencyScript, /BaselinePath/u);
  assert.match(efficiencyScript, /pairingKeyHash/u);
  assert.match(efficiencyGate, /MaximumResponsivenessRegressionPercent/u);
  assert.match(efficiencyGate, /same non-empty pairing key/u);
  [portugueseReference, englishReference].forEach(document => {
    assert.match(document, /AgentMetrics/u);
  });
  [portugueseManual, englishManual].forEach(document => {
    assert.match(document, /agentDecision/u);
    assert.match(document, /agentToolStep/u);
    assert.match(document, /unknown/u);
    assert.match(document, /\/tools/u);
    assert.match(document, /DUnitX/u);
  });
  [portugueseCompactionGuide, englishCompactionGuide].forEach(document => {
    assert.match(document, /agentRunSummary/u);
    assert.match(document, /usageStatus=unknown/u);
    assert.match(document, /agentReportedFailure/u);
    assert.match(document, /emptyToolName/u);
    assert.match(document, /repeatedToolCall/u);
    assert.match(document, /suppressedToolCallCount/u);
    assert.match(document, /successful_result_already_available/u);
    assert.match(document, /Measure-RadIA\.AgentEfficiency\.ps1/u);
    assert.match(document, /Test-RadIA\.AgentEfficiencyGate\.ps1/u);
    assert.match(document, /AgentEfficiencyBaseline\.json/u);
    assert.match(document, /PairingKey/u);
  });
});


test('response language and agent question routing are documented in both languages', () => {
  for (const suffix of ['.pt-BR', '']) {
    for (const name of ['reference/settings_reference', 'guides/user_manual']) {
      const content = fs.readFileSync(documentationPath(`${name}${suffix}.md`), 'utf8');
      for (const label of ['Preferred response language', 'Automatic', 'None', 'Inject Delphi version']) {
        assert.ok(content.includes(label), `${name}${suffix}: ${label}`);
      }
    }
    const routing = fs.readFileSync(documentationPath(`reference/intent_routing${suffix}.md`), 'utf8');
    assert.match(routing, /Chat/u);
    assert.match(routing, /Agent Runtime|agent runtime/u);
  }
});


test('terminal guides explain theme changes and explicit ANSI color boundaries', () => {
  for (const suffix of ['.pt-BR', '']) {
    const guide = fs.readFileSync(documentationPath(`guides/terminal${suffix}.md`), 'utf8');
    assert.match(guide, /ANSI/u);
    assert.match(guide, /seleção|selection/u);
    assert.match(guide, /rolagem|scrolling/u);
    const reference = fs.readFileSync(documentationPath(`reference/settings_reference${suffix}.md`), 'utf8');
    assert.ok(reference.includes(`../guides/terminal${suffix}.md#`));
  }
});


test('English is the default while Portuguese documentation and author-language thanks remain available', () => {
  const readme = fs.readFileSync('README.md', 'utf8');
  const portugueseReadme = fs.readFileSync('README.pt-BR.md', 'utf8');
  const rules = fs.readFileSync('agents.md', 'utf8');
  const portugueseRules = fs.readFileSync('agents.pt-BR.md', 'utf8');
  const policy = fs.readFileSync(documentationPath('development/documentation_policy.md'), 'utf8');
  assert.match(readme, /AI assistant integrated into Delphi/u);
  assert.match(readme, /README\.pt-BR\.md/u);
  assert.match(portugueseReadme, /Assistente de IA integrado ao Delphi/u);
  assert.match(portugueseReadme, /\[English\]\(README\.md\)/u);
  assert.match(rules, /English \(en-US\).*by default/u);
  assert.match(rules, /explicit user language preference/u);
  assert.match(rules, /Confirm publication/u);
  assert.match(rules, /before closing/u);
  assert.match(portugueseRules, /antes de fechar/u);
  assert.match(policy, /base file in English/u);
  assert.match(policy, /\.pt-BR\.md/u);
  assert.equal(fs.existsSync('README.en.md'), false);
});


test('thinking bar guidance documents levels keyboard interaction and commit behavior in both languages', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/user_guide_chat_sessions', 'reference/settings_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      for (const label of ['Thinking', 'Low', 'Medium', 'High', 'Extra high', 'Home', 'End']) {
        assert.ok(content.includes(label), `${name}${suffix}: ${label}`);
      }
    }
  }
});


test('narrow picker guidance preserves complete selection information in both languages', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/user_guide_chat_sessions', 'reference/settings_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      assert.match(content, /620 px/u);
      assert.match(content, /360 px/u);
      assert.match(content, /accessible|acessível/u);
    }
  }
});


test('grouped model catalogs document search and fallback boundaries in both languages', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/user_guide_chat_sessions', 'reference/settings_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      assert.match(content, /fallback/u);
      assert.match(content, /provider|provedor/u);
    }
  }
});


test('picker scrolling boundaries are documented in both languages', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/user_guide_chat_sessions', 'reference/settings_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      assert.match(content, /Only the model list scrolls|Somente a lista de modelos tem rolagem/u);
      assert.match(content, /Thinking footer stay visible|rodapé Thinking permanecem visíveis/u);
    }
  }
});


test('effective picker guidance explains scope precedence and CLI model ownership', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/user_guide_chat_sessions', 'reference/settings_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      assert.match(content, /Model managed by CLI/u);
      assert.match(content, /Scope/u);
      assert.match(content, /source|origem/u);
    }
  }
});


test('thinking guidance discloses adapter support and conversational override', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/user_guide_chat_sessions', 'reference/settings_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      assert.match(content, /only Codex CLI|apenas Codex CLI/u);
      assert.match(content, /Thinking managed by route/u);
      assert.match(content, /conversational requests use Low|conversacionais usam Low/u);
    }
  }
});


test('agent persistence and bounded decision repair are documented in both languages', () => {
  for (const suffix of ['', '.pt-BR']) {
    const content = fs.readFileSync(`docs/guides/autonomous_execution_contract${suffix}.md`, 'utf8');
    for (const term of ['SaveActiveFile', 'GetEditorContent', 'fileName', 'expectedRevision',
      'unsaved_task_buffers', 'fileNames', 'maxTotalCharacters', 'remainingFileNames']) {
      assert.ok(content.includes(term), `Missing ${term} in ${suffix || 'English'}`);
    }
    assert.match(content, /at most one|no máximo uma/u);
    assert.match(content, /without repeating|sem repetir/u);
  }
});

test('real-model benchmark guidance requires native completion and complete source reads', () => {
  for (const suffix of ['', '.pt-BR']) {
    const content = fs.readFileSync(`docs/guides/agent_result_compaction${suffix}.md`, 'utf8');
    assert.match(content, /Invoke-RadIA\.RealModelBenchmark\.mjs --repetitions=1/u);
    assert.match(content, /--probe-fixtures/u);
    assert.match(content, /native build executable|executável\s+gerado no build nativo/u);
    assert.match(content, /without truncation|sem truncamento/u);
    assert.match(content, /Fewer than 20 verified|Menos de 20 pares verificados/u);
    assert.match(content, /never counted as savings|sem serem contabilizados como economia/u);
  }
});

test('conditional tool completion documents validation and compatibility', () => {
  for (const suffix of ['', '.pt-BR']) {
    const content = fs.readFileSync(`docs/guides/autonomous_execution_contract${suffix}.md`, 'utf8');
    assert.match(content, /completionMessage/u);
    assert.match(content, /tool success|após sucesso/u);
    assert.match(content, /completion check|validações de\s+conclusão/u);
    assert.match(content, /separate completion decision|decisão separada/u);
  }
});

test('equivalent patch completion documents revision and success boundaries', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/autonomous_execution_contract', 'reference/internal_tools_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      assert.match(content, /base revisions|revisões-base/u);
      assert.match(content, /proposed revisions|revisões propostas/u);
      assert.match(content, /successful application|aplicação\s+bem-sucedida/u);
      assert.match(content, /remain pending|still block completion|continuam pendentes|continuam bloqueando/u);
    }
  }
});

test('bounded editor reads document Balanced recovery and global budget boundaries', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/agent_result_compaction', 'reference/internal_tools_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      assert.match(content, /4096/u);
      assert.match(content, /Balanced/u);
      assert.match(content, /tight context budgets|orçamentos restritos|orçamentos\s+restritos/u);
    }
  }
});

test('agent task save normalization preserves consent and concurrent edit boundaries', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/autonomous_execution_contract', 'reference/internal_tools_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      assert.match(content, /argumentsNormalized/u);
      assert.match(content, /SaveActiveFile and SaveTaskFiles|SaveActiveFile e SaveTaskFiles/u);
      assert.match(content, /concurrent|concorrente/u);
      assert.match(content, /consent/u);
      assert.match(content, /objective|objetivo/u);
    }
  }
});

test('extension update recovery documents preservation across cleanup retries', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/declarative_extensions', 'reference/extension_catalog']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      assert.match(content, /cleanup or reload|limpeza ou o recarregamento/u);
      assert.match(content, /restored resources|restored files|recursos já restaurados|arquivos restaurados/u);
      assert.match(content, /remain intact|does not remove|permanecem intactos|não remove/u);
    }
  }
});

test('closed-file encoding documentation explains preservation and legacy limits', () => {
  for (const suffix of ['', '.pt-BR']) {
    const guide = fs.readFileSync(`docs/guides/semantic_refactoring${suffix}.md`, 'utf8');
    const reference = fs.readFileSync(`docs/reference/internal_tools_reference${suffix}.md`, 'utf8');
    for (const content of [guide, reference]) {
      for (const encoding of ['UTF-8', 'UTF-16', 'ANSI', 'Windows']) {
        assert.ok(content.includes(encoding));
      }
      assert.match(content, /reject.*character loss|rejeitam.*perda de caracteres|perderia caracteres/u);
    }
    assert.match(guide, /Other legacy code pages|outras páginas de código legadas/u);
    assert.match(guide, /unchanged suffix|sufixo inalterado/u);
    assert.match(guide, /LF or CRLF|LF ou CRLF/u);
    assert.match(guide, /in Delphi first|primeiro o arquivo no Delphi/u);
  }
});

test('usage diagnostics distinguish CLI responses from local and provider caches', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/agent_result_compaction', 'reference/settings_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      assert.match(content, /Codex CLI/u);
      assert.match(content, /local response.cache|cache local de respostas/u);
      assert.match(content, /prefix.cache|cache de prefixo/u);
      assert.match(content, /CLI session recovery|recovered session|recuperação de sessão CLI|recuperar uma sessão/u);
    }
  }
});

test('FireDAC and grouped reversal guidance require saved revisions before disk builds', () => {
  for (const suffix of ['', '.pt-BR']) {
    const contract = fs.readFileSync(`docs/guides/autonomous_execution_contract${suffix}.md`, 'utf8');
    const guide = fs.readFileSync(`docs/guides/firedac_advisor${suffix}.md`, 'utf8');
    const reference = fs.readFileSync(`docs/reference/internal_tools_reference${suffix}.md`, 'utf8');
    assert.match(contract, /does not count as saving|não equivale a salvá/u);
    for (const content of [contract, guide, reference]) {
      assert.match(content, /FireDAC/u);
      assert.match(content, /disk build|build em disco/u);
      assert.match(content, /reversal|revert|reversão|reversões/iu);
    }
    assert.match(guide, /expected revisions|revisões esperadas/u);
    assert.match(guide, /memory.only|somente em memória/u);
    assert.match(guide, /AsString := '1'/u);
    assert.match(guide, /AsLargeInt := 1/u);
    assert.match(guide, /Dynamic string expressions|Expressões de string dinâmicas/u);
  }
});

test('compact footer documentation covers default state and narrow advanced entry point', () => {
  for (const suffix of ['', '.pt-BR']) {
    for (const name of ['guides/user_guide_chat_sessions', 'reference/settings_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      assert.match(content, /start collapsed|iniciam recolhidas/u);
      assert.match(content, /420 px/u);
      assert.match(content, /ellipsis|reticências/u);
      assert.match(content, /More/u);
      assert.match(content, /Less/u);
    }
  }
});
