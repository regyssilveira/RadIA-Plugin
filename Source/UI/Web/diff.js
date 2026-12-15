/* global Diff, Diff2Html */

let currentHunkIndex = 0;
let currentOriginal = '';
let currentRenderId = '';
let fullPatch = null;
let hunkSelections = [];

function clonePatchWithSelectedHunks() {
  const cloned = globalThis.structuredClone(fullPatch);
  cloned.hunks = cloned.hunks.filter((_, index) => hunkSelections[index]);
  return cloned;
}

function composeSelectedContent() {
  if (!hunkSelections.some(Boolean)) return currentOriginal;
  try {
    return Diff.applyPatch(
      currentOriginal,
      clonePatchWithSelectedHunks()
    );
  } catch {
    return null;
  }
}

function postSelection() {
  if (!fullPatch) return;
  const acceptedCount = hunkSelections.filter(Boolean).length;
  const selectedContent = composeSelectedContent();
  const errorElement = document.getElementById('selection-error');
  if (typeof selectedContent !== 'string') {
    errorElement.textContent = 'Unable to compose the selected diff blocks.';
    errorElement.style.display = 'block';
    return;
  }
  errorElement.style.display = 'none';
  document.getElementById('selection-summary').textContent =
    `${acceptedCount} of ${hunkSelections.length} blocks selected`;
  if (globalThis.chrome?.webview) {
    globalThis.chrome.webview.postMessage(JSON.stringify({
      action: 'selection_changed',
      renderId: currentRenderId,
      modified: selectedContent,
      acceptedCount,
      totalCount: hunkSelections.length
    }));
  }
}

function focusHunk(index) {
  const controls = Array.from(document.querySelectorAll('.hunk-control'));
  if (controls.length === 0) {
    return;
  }
  currentHunkIndex = (index + controls.length) % controls.length;
  controls.forEach((control, controlIndex) => {
    control.classList.toggle('current', controlIndex === currentHunkIndex);
  });
  controls[currentHunkIndex].scrollIntoView({
    behavior: 'smooth',
    block: 'nearest'
  });
}

function updateHunkControl(index) {
  const control = document.querySelector(`[data-hunk-index="${index}"]`);
  if (!control) {
    return;
  }
  control.classList.toggle('rejected', !hunkSelections[index]);
  control.querySelector('.accept-hunk').classList.toggle(
    'active',
    hunkSelections[index]
  );
  control.querySelector('.accept-hunk').setAttribute(
    'aria-pressed',
    String(hunkSelections[index])
  );
  control.querySelector('.reject-hunk').classList.toggle(
    'active',
    !hunkSelections[index]
  );
  control.querySelector('.reject-hunk').setAttribute(
    'aria-pressed',
    String(!hunkSelections[index])
  );
}

function setHunkSelection(index, accepted) {
  if (index < 0 || index >= hunkSelections.length) {
    return;
  }
  hunkSelections[index] = accepted;
  updateHunkControl(index);
  focusHunk(index);
  postSelection();
}

function renderHunkControls() {
  const container = document.getElementById('hunk-controls');
  container.replaceChildren();
  fullPatch.hunks.forEach((hunk, index) => {
    const control = document.createElement('div');
    control.className = 'hunk-control';
    control.dataset.hunkIndex = String(index);
    control.setAttribute('aria-label', `Diff block ${index + 1}`);

    const label = document.createElement('span');
    label.textContent =
      `Block ${index + 1}: -${hunk.oldStart},${hunk.oldLines} ` +
      `+${hunk.newStart},${hunk.newLines}`;

    const acceptButton = document.createElement('button');
    acceptButton.className = 'accept-hunk active';
    acceptButton.textContent = 'Accept';
    acceptButton.setAttribute('aria-pressed', 'true');
    acceptButton.addEventListener('click', () => {
      setHunkSelection(index, true);
    });

    const rejectButton = document.createElement('button');
    rejectButton.className = 'reject-hunk';
    rejectButton.textContent = 'Reject';
    rejectButton.setAttribute('aria-pressed', 'false');
    rejectButton.addEventListener('click', () => {
      setHunkSelection(index, false);
    });

    control.append(label, acceptButton, rejectButton);
    container.appendChild(control);
  });
  if (fullPatch.hunks.length === 0) {
    document.getElementById('selection-summary').textContent =
      'No changed blocks were generated.';
  } else {
    focusHunk(0);
  }
}

function renderDiff(renderId, fileName, originalCode, modifiedCode) {
  try {
    currentOriginal = originalCode;
    currentRenderId = renderId;
    const patch = Diff.createPatch(
      fileName,
      originalCode,
      modifiedCode,
      'Original',
      'Suggested Refactoring'
    );
    fullPatch = Diff.parsePatch(patch)[0];
    hunkSelections = fullPatch.hunks.map(() => true);

    const diffHtml = Diff2Html.html(patch, {
      drawFileList: false,
      matching: 'lines',
      outputFormat: 'side-by-side'
    });

    document.getElementById('diff-output').innerHTML = diffHtml;
    renderHunkControls();
    postSelection();
  } catch (err) {
    const output = document.getElementById('diff-output');
    output.textContent = `Error generating diff: ${err.message}`;
    output.style.color = 'red';
  }
}

function setTheme(theme) {
  document.body.className = '';
  document.body.classList.add(theme + '-theme');
}

if (globalThis.chrome?.webview) {
  globalThis.chrome.webview.addEventListener('message', event => {
    if (event.origin && event.origin !== '' && !event.origin.startsWith('file://')) {
      return;
    }
    const data = event.data;
    if (data.action === 'render') {
      renderDiff(
        data.renderId,
        data.fileName,
        data.original,
        data.modified
      );
    } else if (data.action === 'set_theme') {
      setTheme(data.theme);
    } else if (data.action === 'navigate') {
      const delta = data.direction === 'prev' ? -1 : 1;
      focusHunk(currentHunkIndex + delta);
    }
  });
}
