const test = require('node:test');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const repositoryRoot = path.resolve('.');
const webRoot = path.join(repositoryRoot, 'Source', 'UI', 'Web');
const chatHtml = fs.readFileSync(path.join(webRoot, 'chat.html'), 'utf8');
const chatJs = fs.readFileSync(path.join(webRoot, 'chat.js'), 'utf8');
const chatCss = fs.readFileSync(path.join(webRoot, 'chat.css'), 'utf8');

test('composer exposes an accessible follow-up queue while a turn is active', () => {
  assert.match(chatHtml, /id="btn-queue-prompt"[^>]*title="Queue this message/u);
  assert.match(chatHtml, /aria-label="Queue message after current response"/u);
  assert.match(chatHtml, /<output id="queued-prompts"[^>]*aria-live="polite"/u);
  assert.match(chatHtml, /id="btn-edit-queued"[^>]*title=/u);
  assert.match(chatHtml, /id="btn-clear-queued"[^>]*title=/u);
});

test('composer queue is bounded and dispatches only after the active turn', () => {
  assert.match(chatJs, /MAX_QUEUED_PROMPTS = 5/u);
  assert.match(chatJs, /if \(requestInProgress \|\| queuedPrompts\.length === 0\) return/u);
  assert.match(
    chatJs,
    /if \(!inProgress\)\s*\{\s*setTimeout\(dispatchNextQueuedPrompt, 0\);/u
  );
  assert.match(chatJs, /if \(requestInProgress\) queuePrompt\(\)/u);
  assert.match(chatJs, /queuedPrompts\.length = 0/u);
});

test('queued follow-ups remain visible without widening the composer', () => {
  assert.match(chatCss, /#queued-prompts-text[\s\S]*text-overflow: ellipsis/u);
  assert.match(chatCss, /#btn-queue-prompt\.hidden[\s\S]*display: none/u);
  assert.match(chatCss, /@media \(max-width: 520px\)[\s\S]*\.execution-route,[\s\S]*display: none/u);
});

test('header compacts actions before content becomes crowded', () => {
  assert.match(
    chatCss,
    /@media \(max-width: 1100px\)[\s\S]*\.header-action-btn \.btn-label[\s\S]*display: none/u
  );
  assert.match(chatCss, /\.execution-route \{[\s\S]*text-overflow: ellipsis/u);
  assert.match(chatHtml, /class="header-title"[^>]*>RadIA</u);
});

test('composer separates execution and context into responsive rows', () => {
  assert.match(chatCss, /#chat-wrapper[\s\S]*min-width: 0/u);
  assert.match(chatCss, /#chat-footer[\s\S]*min-width: 0[\s\S]*width: 100%/u);
  assert.match(chatHtml, /composer-control-row composer-execution-row/u);
  assert.match(chatHtml, /composer-control-row composer-context-row/u);
  assert.match(
    chatCss,
    /\.composer-execution-row\s*\{\s*display: flex;\s*flex-wrap: nowrap/u
  );
  assert.match(
    chatCss,
    /\.composer-context-row[\s\S]*grid-template-columns: repeat\(3, minmax\(0, 1fr\)\)/u
  );
  assert.match(chatCss, /\.composer-context-row \.composer-route[\s\S]*grid-column: 1 \/ -1/u);
  assert.match(chatCss, /\.composer-executor-control select[\s\S]*max-width: none/u);
  assert.match(
    chatCss,
    /@media \(max-width: 360px\)[\s\S]*\.composer-control-label[\s\S]*display: none/u
  );
});

test('composer keeps advanced execution choices out of the initial reading path', () => {
  assert.match(chatHtml, /id="btn-composer-advanced"[^>]*aria-expanded="false"/u);
  assert.match(chatHtml, /composer-context-row hidden[\s\S]*id="composer-advanced-options"/u);
  assert.match(chatHtml, /composer-advanced-options[\s\S]*id="select-execution-route"/u);
  assert.match(chatJs, /function setComposerAdvancedVisible\(visible\)/u);
  assert.match(chatJs, /setComposerAdvancedVisible\(visible\)/u);
});

test('composer exposes reasoning effort as an explicit user choice', () => {
  assert.match(chatHtml, /id="select-reasoning-effort"/u);
  assert.match(
    chatHtml,
    /composer-execution-row[\s\S]*id="select-reasoning-effort"[\s\S]*id="btn-composer-advanced"/u
  );
  assert.match(chatHtml, /<option value="medium" selected>Medium<\/option>/u);
  assert.match(chatJs, /action: 'set_reasoning_effort'/u);
  assert.match(chatJs, /data\.reasoningEffort \|\| 'medium'/u);
  assert.match(chatHtml, /type="range" id="thinking-effort-slider" min="0" max="3" step="1"/u);
  assert.match(chatJs, /function updateEffortSelection\(effort = 'medium'\)/u);
  assert.match(chatCss, /#thinking-effort-slider:focus-visible/u);
});

test('welcome screen starts with goals while keeping the complete platform visible', () => {
  assert.match(chatJs, /What do you want to accomplish\?/u);
  assert.match(chatJs, /Understand this project/u);
  assert.match(chatJs, /Fix a problem/u);
  assert.match(chatJs, /Create something/u);
  assert.match(chatJs, /Debug an application/u);
  assert.match(chatJs, /Code<\/span><span>Build<\/span><span>Tests<\/span><span>Debugger/u);
  assert.match(chatJs, /Form Designer<\/span><span>Terminal<\/span><span>MCP<\/span><span>Skills/u);
  assert.match(chatJs, /setPromptText\('\/help'\)/u);
});

test('welcome actions prepare requests without sending automatically', () => {
  assert.match(chatJs, /button\.addEventListener\('click', \(\) => setPromptText\(action\.command\)\)/u);
  assert.doesNotMatch(
    chatJs,
    /welcome-action-btn[\s\S]{0,500}postMessageToDelphi\(\{ action: 'send_prompt'/u
  );
});


test('combined response picker summarizes choices and restores keyboard focus', () => {
  const attributes = {};
  let focused = '';
  let filtered = null;
  const context = {
    activeExecutionRoute: {}, thinkingEffortAvailable: true,
    selectProvider: { selectedOptions: [{ textContent: 'OpenAI' }] },
    selectModel: { selectedOptions: [{ textContent: 'model-example' }] },
    reasoningEffortSelector: { selectedOptions: [{ textContent: 'High' }] },
    responsePickerSummary: { textContent: '' },
    responsePickerCompactModel: { textContent: '' },
    responsePickerTrigger: {
      setAttribute: (key, value) => { attributes[key] = value; },
      focus: () => { focused = 'trigger'; }
    },
    responsePickerPanel: { hidden: true },
    modelSearchInput: { value: 'old search', focus: () => { focused = 'search'; } },
    filterModels: query => { filtered = query; }
  };
  const helpers = chatJs.slice(chatJs.indexOf('function updateResponsePickerSummary()'),
    chatJs.indexOf("responsePickerTrigger.addEventListener('click'"));
  vm.runInNewContext(helpers, context);
  context.updateResponsePickerSummary();
  assert.equal(context.responsePickerSummary.textContent, 'OpenAI / model-example / High');
  assert.equal(context.responsePickerCompactModel.textContent, 'model-example');
  assert.match(attributes['aria-label'], /OpenAI \/ model-example \/ High/u);
  context.activeExecutionRoute = {
    provider: 'Scoped provider', model: 'request-model', providerOrigin: 'project', modelOrigin: 'request'
  };
  context.updateResponsePickerSummary();
  assert.equal(context.responsePickerSummary.textContent, 'Scoped provider / request-model / High');
  assert.match(attributes['aria-label'], /Provider source: project; Model source: request/u);
  context.activeExecutionRoute = { orchestrator: 'external-cli', displayName: 'Codex', executorOrigin: 'session' };
  context.updateResponsePickerSummary();
  assert.equal(context.responsePickerCompactModel.textContent, 'Model managed by CLI');
  assert.match(attributes['aria-label'], /Executor source: session/u);
  context.setResponsePickerOpen(true);
  assert.equal(context.responsePickerPanel.open, true);
  assert.equal(context.responsePickerPanel.hidden, false);
  assert.equal(attributes['aria-expanded'], 'true');
  assert.equal(filtered, '');
  assert.equal(focused, 'search');
  context.setResponsePickerOpen(false, true);
  assert.equal(context.responsePickerPanel.open, false);
  assert.equal(context.responsePickerPanel.hidden, true);
  assert.equal(attributes['aria-expanded'], 'false');
  assert.equal(focused, 'trigger');
});

test('combined response picker contains all choices and constrains narrow layouts', () => {
  const picker = chatHtml.split('id="response-picker"')[1].split('id="btn-composer-advanced"')[0];
  for (const id of ['select-provider', 'select-model', 'select-reasoning-effort', 'model-search-input']) {
    assert.ok(picker.includes(`id="${id}"`));
  }
  assert.match(picker, /aria-haspopup="dialog"/u);
  assert.match(picker, /<dialog class="response-picker-panel"/u);
  assert.match(picker, /response-picker-brain/u);
  assert.match(chatCss, /width: min\(360px, calc\(100vw - 32px\)\)/u);
  assert.match(chatCss, /max-height: min\(65vh, 460px\)/u);
  assert.match(chatJs, /responsePickerTrigger.disabled = requestInProgress/u);
});


test('combined picker is explained in the guide and central settings reference', () => {
  for (const suffix of ['.pt-BR', '']) {
    for (const name of ['guides/user_guide_chat_sessions', 'reference/settings_reference']) {
      const content = fs.readFileSync(`docs/${name}${suffix}.md`, 'utf8');
      for (const label of ['Provider', 'Model', 'Thinking']) assert.ok(content.includes(label));
    }
  }
});


test('thinking slider synchronizes all levels and sends only committed choices to the host', () => {
  const attributes = {};
  const properties = {};
  const events = [];
  let summaryUpdates = 0;
  const context = {
    thinkingEffortAvailable: true, thinkingEffortSupportDescription: '', requestInProgress: false,
    thinkingEffortSlider: {
      value: '1',
      setAttribute: (key, value) => { attributes[key] = value; },
      style: { setProperty: (key, value) => { properties[key] = value; } }
    },
    thinkingEffortValue: { textContent: '' },
    thinkingEffortDescription: { textContent: '' },
    reasoningEffortSelector: { value: '', dispatchEvent: event => events.push(event.type) },
    updateResponsePickerSummary: () => { summaryUpdates++; },
    Event: class { constructor(type) { this.type = type; } }
  };
  const levels = chatJs.slice(chatJs.indexOf('const THINKING_EFFORTS = ['),
    chatJs.indexOf('];', chatJs.indexOf('const THINKING_EFFORTS = [')) + 2);
  const helpers = chatJs.slice(chatJs.indexOf('function updateThinkingAvailability(route)'),
    chatJs.indexOf("thinkingEffortSlider.addEventListener('input'"));
  vm.runInNewContext(levels + helpers, context);
  const expected = [
    ['low', 'Low'], ['medium', 'Medium'], ['high', 'High'], ['xhigh', 'Extra high']
  ];
  expected.forEach(([value, label], index) => {
    context.updateEffortSelection(value);
    assert.equal(context.thinkingEffortSlider.value, String(index));
    assert.equal(context.reasoningEffortSelector.value, value);
    assert.equal(context.thinkingEffortValue.textContent, label);
    assert.equal(attributes['aria-valuetext'], label);
    assert.ok(context.thinkingEffortDescription.textContent.length > 10);
  });
  assert.equal(properties['--thinking-progress'], '100%');
  assert.equal(events.length, 0, 'host-driven updates must not echo changes');
  context.thinkingEffortSlider.value = '0';
  context.applyThinkingSliderValue(false);
  assert.equal(context.reasoningEffortSelector.value, 'low');
  assert.equal(events.length, 0, 'drag preview must not send requests');
  context.applyThinkingSliderValue(true);
  assert.deepEqual(events, ['change']);
  context.updateEffortSelection('unsupported');
  assert.equal(context.reasoningEffortSelector.value, 'medium');
  assert.equal(context.thinkingEffortSlider.value, '1');
  assert.ok(summaryUpdates >= 7);
  context.updateThinkingAvailability({ thinkingEnabled: false, thinkingSupport: 'Unsupported route' });
  assert.equal(context.thinkingEffortSlider.disabled, true);
  assert.equal(context.thinkingEffortDescription.textContent, 'Unsupported route');
  context.applyThinkingSliderValue(true);
  assert.deepEqual(events, ['change'], 'unsupported routes must not submit a preference');
  context.requestInProgress = true;
  context.updateThinkingAvailability({ thinkingEnabled: true, thinkingSupport: 'Codex only' });
  assert.equal(context.thinkingEffortSlider.disabled, true);
  context.requestInProgress = false;
  context.updateThinkingAvailability({ thinkingEnabled: true, thinkingSupport: 'Codex only' });
  assert.equal(context.thinkingEffortSlider.disabled, false);
  assert.match(context.thinkingEffortDescription.textContent, /Codex only/u);
});

test('thinking uses a native keyboard slider and keeps the response menu open', () => {
  assert.match(chatHtml, /aria-valuetext="Medium" aria-describedby="thinking-effort-description"/u);
  assert.match(chatHtml, /Home selects Low and End selects Extra high/u);
  assert.match(chatJs, /thinkingEffortSlider.disabled = requestInProgress/u);
  const helper = chatJs.slice(chatJs.indexOf('function applyThinkingSliderValue(commit)'),
    chatJs.indexOf('function toggleModelDropdown()'));
  assert.doesNotMatch(helper, /setResponsePickerOpen/u);
  assert.doesNotMatch(chatHtml, /id="effort-dropdown-trigger"/u);
});


test('narrow response picker keeps the full accessible summary while reducing visible text', () => {
  assert.match(chatHtml, /id="response-picker-compact-model" aria-hidden="true"/u);
  const narrow = chatCss.slice(chatCss.lastIndexOf('@media (max-width: 620px)'));
  assert.match(narrow, /#response-picker-summary\s*\{\s*display: none/u);
  assert.match(narrow, /#response-picker-compact-model\s*\{\s*display: block/u);
  const smallest = chatCss.slice(chatCss.lastIndexOf('@media (max-width: 360px)'));
  assert.match(smallest, /#response-picker-compact-model\s*\{\s*display: none/u);
  assert.match(smallest, /width: 32px/u);
  assert.match(chatJs, /responsePickerTrigger.setAttribute\('aria-label', responsePickerTrigger.title\)/u);
});


test('grouped model search matches providers and models without changing configuration', () => {
  const context = {};
  const helper = chatJs.slice(chatJs.indexOf('function getProviderModelGroups('),
    chatJs.indexOf('function selectProviderModel('));
  vm.runInNewContext(helper, context);
  const catalog = [
    { value: 'beta', name: 'Beta', models: ['fast', 'deep', 'deep'] },
    { value: 'alpha', name: 'Alpha', models: ['fast', 'balanced'] },
    { value: 'empty', name: 'Empty', models: [] }
  ];
  assert.equal(context.getProviderModelGroups(catalog)[0].value, 'alpha');
  assert.equal(context.getProviderModelGroups(catalog, 'BETA')[0].models.length, 2);
  assert.equal(context.getProviderModelGroups(catalog, 'fast').length, 2);
  assert.equal(context.getProviderModelGroups(catalog, 'missing').length, 0);
  assert.equal(catalog[0].models.length, 3, 'search must not mutate the source catalog');
});

test('choosing a grouped model submits its provider as one guarded action', () => {
  const sent = [];
  const context = {
    requestInProgress: false, modelSelectionEnabled: true,
    postMessageToDelphi: message => sent.push(message), setResponsePickerOpen: () => {}
  };
  const helper = chatJs.slice(chatJs.indexOf('function selectProviderModel('),
    chatJs.indexOf('function renderProviderModelGroups('));
  vm.runInNewContext(helper, context);
  context.selectProviderModel('alpha', 'balanced');
  assert.equal(sent.length, 1);
  assert.equal(sent[0].action, 'change_provider_model');
  assert.equal(sent[0].provider, 'alpha');
  assert.equal(sent[0].model, 'balanced');
  context.requestInProgress = true;
  context.selectProviderModel('beta', 'fast');
  assert.equal(sent.length, 1);
});


test('model catalog owns scrolling while search and thinking remain in the panel layout', () => {
  const panel = chatCss.slice(chatCss.indexOf('.response-picker-panel {'),
    chatCss.indexOf('.response-picker-panel[hidden]'));
  assert.match(panel, /flex-direction: column/u);
  assert.match(panel, /overflow: hidden/u);
  const footer = chatCss.slice(chatCss.indexOf('.thinking-effort-section {'),
    chatCss.indexOf('.thinking-effort-heading {'));
  assert.match(footer, /position: static/u);
  assert.match(footer, /flex: 0 0 auto/u);
  const list = chatCss.slice(chatCss.lastIndexOf('.response-picker-panel #model-options-list {'));
  assert.match(list, /min-height: 0/u);
  assert.match(list, /overflow-y: auto/u);
  assert.match(list, /max-height: none/u);
});


test('compact composer preserves accessible advanced controls through repeated toggles', () => {
  const attributes = {};
  const label = { textContent: 'More' };
  let hidden = true;
  const context = {
    composerAdvancedOptions: { classList: { toggle: (name, value) => {
      assert.equal(name, 'hidden'); hidden = value;
    } } },
    btnComposerAdvanced: {
      setAttribute: (name, value) => { attributes[name] = value; },
      querySelector: () => label
    }
  };
  const helper = chatJs.slice(chatJs.indexOf('function setComposerAdvancedVisible(visible)'),
    chatJs.indexOf('let activeExecutionRoute ='));
  vm.runInNewContext(helper, context);
  for (const visible of [false, true, false]) {
    context.setComposerAdvancedVisible(visible);
    assert.equal(hidden, !visible);
    assert.equal(attributes['aria-expanded'], String(visible));
    assert.equal(label.textContent, visible ? 'Less' : 'More');
    assert.match(attributes['aria-label'], visible ? /Hide/u : /Show/u);
  }
  assert.match(chatHtml, /composer-advanced-icon[^>]*aria-hidden="true"/u);
  const primary = chatCss.slice(chatCss.indexOf('.composer-execution-row > .composer-mode-toggle {'));
  assert.match(primary, /width: auto/u);
  assert.match(primary, /flex: 0 0 auto/u);
  assert.match(primary, /min-height: 28px/u);
});


test('model refresh targets its provider and retains a custom effective model', () => {
  const options = [];
  const context = {
    modelSelectionEnabled: true,
    responseProviderCatalog: [
      { value: 'global', models: ['global-model'] }, { value: 'scoped', models: ['old'] }
    ],
    selectProvider: { value: 'global' },
    selectModel: { replaceChildren: () => { options.length = 0; }, appendChild: item => options.push(item) },
    document: { createElement: () => ({}) },
    modelDropdownValue: { textContent: '' }, modelSearchInput: { value: '' },
    renderProviderModelGroups: () => {}, applyModelSelectionState: () => {}, updateComposerRoute: () => {}
  };
  const helper = chatJs.slice(chatJs.indexOf('function updateModelsList('),
    chatJs.indexOf('function continueNaturalVclSmokeAfterRequest()'));
  vm.runInNewContext(helper, context);
  context.updateModelsList(['known-model'], 'request-model', true, 'scoped');
  assert.deepEqual(context.responseProviderCatalog[0].models, ['global-model']);
  assert.equal(context.responseProviderCatalog[1].models.join(','), 'known-model,request-model');
  assert.equal(options.find(option => option.selected).value, 'request-model');
  assert.equal(context.modelDropdownValue.textContent, 'request-model');
});
