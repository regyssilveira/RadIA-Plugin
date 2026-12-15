const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');

const webRoot = path.resolve('Source/UI/Web');
const chat = fs.readFileSync(path.join(webRoot, 'chat.js'), 'utf8');

function routine(name) {
  const declaration = new RegExp(`(?:async )?function ${name}\\(`, 'u').exec(chat);
  assert.ok(declaration, `Missing routine ${name}`);
  const start = declaration.index;
  const next = /\n(?:async )?function /u.exec(chat.substring(start + declaration[0].length));
  assert.ok(next, `Missing boundary after ${name}`);
  return chat.substring(start, start + declaration[0].length + next.index);
}

test('clipboard feedback handles success, rejection and unavailable clipboard without false success', async () => {
  for (const mode of ['success', 'rejected', 'unavailable']) {
    const copied = [];
    const statuses = [];
    const timers = [];
    const context = {
      navigator: mode === 'unavailable' ? {} : {
        clipboard: { writeText: async text => {
          if (mode === 'rejected') throw new Error('Clipboard denied');
          copied.push(text);
        } }
      },
      SVG_ICONS: { check: 'checked' },
      showTransientStatus: text => statuses.push(text),
      setTimeout: callback => timers.push(callback)
    };
    vm.createContext(context);
    vm.runInContext(routine('copyTextWithFeedback'), context);
    const button = { innerHTML: 'copy icon' };
    const result = await context.copyTextWithFeedback(button, 'procedure Run;');
    assert.equal(result, mode === 'success');
    if (mode === 'success') {
      assert.deepEqual(copied, ['procedure Run;']);
      assert.equal(button.innerHTML, 'checked');
      assert.equal(statuses.length, 0);
      timers[0]();
    } else {
      assert.equal(timers.length, 0);
      assert.match(statuses[0], /copy it manually/u);
    }
    assert.equal(button.innerHTML, 'copy icon');
  }
});

test('delegated code controls route nested icon clicks and reject unregistered payloads', async () => {
  const actions = [];
  const context = {
    _codeRegistry: { cb_1: 'begin end;', cb_empty: '' },
    copyCode: async (button, id) => actions.push(['copy', id]),
    applyCode: id => actions.push(['apply', id]),
    scrollToBlock: id => actions.push(['view', id])
  };
  vm.createContext(context);
  vm.runInContext(routine('handleCodeAction'), context);
  for (const action of ['copy', 'apply', 'view']) {
    const button = { dataset: { codeAction: action, codeId: 'cb_1' } };
    await context.handleCodeAction({ target: { closest: () => button } });
  }
  await context.handleCodeAction({ target: { closest: () => null } });
  await context.handleCodeAction({ target: { closest: () => ({
    dataset: { codeAction: 'apply', codeId: 'not_registered' }
  }) } });
  await context.handleCodeAction({ target: { closest: () => ({
    dataset: { codeAction: 'copy', codeId: 'cb_empty' }
  }) } });
  assert.deepEqual(actions, [
    ['copy', 'cb_1'], ['apply', 'cb_1'], ['view', 'cb_1'], ['copy', 'cb_empty']
  ]);
});

test('code navigation respects reduced motion and finds registered empty code blocks', () => {
  for (const reduced of [true, false]) {
    const scrolls = [];
    const context = {
      _codeRegistry: { cb_empty: '' },
      matchMedia: () => ({ matches: reduced }),
      document: { querySelector: () => ({ closest: () => ({
        scrollIntoView: options => scrolls.push(options.behavior),
        classList: { add() {}, remove() {} }
      }) }) },
      setTimeout: callback => callback()
    };
    vm.createContext(context);
    vm.runInContext(routine('scrollToBlock'), context);
    context.scrollToBlock('cb_empty');
    assert.deepEqual(scrolls, [reduced ? 'instant' : 'smooth']);
  }
});

test('theme initialization works before and after body creation and rejects arbitrary theme names', () => {
  const initializer = fs.readFileSync(path.join(webRoot, 'chat-theme-init.js'), 'utf8');
  for (const theme of ['dark', 'light', 'unexpected']) {
    const document = { documentElement: {}, body: null };
    const context = { document, URLSearchParams: globalThis.URLSearchParams,
      location: { search: `?theme=${theme}` } };
    vm.createContext(context);
    vm.runInContext(initializer, context);
    assert.equal(document.documentElement.className, theme === 'dark' ? 'dark-theme' : 'light-theme');
    document.body = {};
    vm.runInContext(initializer, context);
    assert.equal(document.body.className, document.documentElement.className);
  }
});

test('CSP blocks inline executable code and every local script exists', () => {
  for (const surface of ['chat.html', 'diff.html']) {
    const html = fs.readFileSync(path.join(webRoot, surface), 'utf8');
    const policy = html.match(/http-equiv="Content-Security-Policy"\s+content="([^"]+)"/u)[1];
    assert.match(policy, /script-src 'self';/u);
    assert.doesNotMatch(policy, /unsafe-inline|unsafe-eval/u);
    assert.doesNotMatch(html, /<script\s*>|<style\s*>|\sstyle=|\son(?:click|load|error)=/iu);
    for (const script of html.matchAll(/<script src="([^"]+)"><\/script>/gu)) {
      assert.ok(fs.existsSync(path.join(webRoot, script[1])), `Missing ${script[1]}`);
    }
  }
  assert.doesNotMatch(chat, /\sonclick=/u);
  const html = fs.readFileSync(path.join(webRoot, 'chat.html'), 'utf8');
  for (const icon of html.matchAll(/<svg\b[^>]*>/gu)) {
    assert.match(icon[0], /aria-hidden="true"/u);
  }
});

test('diff composition rejects invalid patch results without posting a false selection', () => {
  const script = fs.readFileSync(path.join(webRoot, 'diff.js'), 'utf8');
  for (const mode of ['throw', 'false', 'undefined', 'valid']) {
    const messages = [];
    const elements = {
      'selection-error': { style: {} },
      'selection-summary': {}
    };
    const context = {
      document: { getElementById: id => elements[id] },
      chrome: { webview: { addEventListener() {}, postMessage: text => messages.push(JSON.parse(text)) } },
      structuredClone: globalThis.structuredClone,
      Diff: { applyPatch() {
        if (mode === 'throw') throw new Error('Invalid patch');
        if (mode === 'false') return false;
        if (mode === 'valid') return 'modified';
        return undefined;
      } }
    };
    vm.createContext(context);
    vm.runInContext(script, context);
    vm.runInContext("currentOriginal = 'original'; fullPatch = { hunks: [{}] }; " +
      'hunkSelections = [true]; postSelection();', context);
    if (mode === 'valid') {
      assert.equal(messages[0].modified, 'modified');
      assert.equal(elements['selection-error'].style.display, 'none');
    } else {
      assert.equal(messages.length, 0);
      assert.equal(elements['selection-error'].style.display, 'block');
      assert.match(elements['selection-error'].textContent, /Unable to compose/u);
    }
    vm.runInContext('hunkSelections = [false]; postSelection();', context);
    assert.equal(messages.at(-1).modified, 'original');
    assert.equal(messages.at(-1).acceptedCount, 0);
  }
});
