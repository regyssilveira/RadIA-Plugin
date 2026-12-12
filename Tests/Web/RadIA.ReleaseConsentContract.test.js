const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');

test('compatible-operation smoke selects the category grant exposed by the consent dialog', () => {
  const dialog = fs.readFileSync('Source/Integration/RadIA.OTA.Consent.pas', 'utf8');
  const smoke = fs.readFileSync('scripts/Test-RadIA.KnowledgeNotifierSmoke.ps1', 'utf8');
  assert.match(dialog, /LSessionCaption := 'Allow category'/u);
  assert.match(smoke, /FindChildByText\(\s*\$consentWindow,\s*"Allow category"/u);
  assert.doesNotMatch(smoke, /FindChildByText\(\s*\$consentWindow,\s*"Trust session"/u);
  assert.match(smoke, /IsWindowEnabled\(\s*\$allowSessionButton/u);
});
