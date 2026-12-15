# User Guide: Chat Panel & Session Management

> Chat can also execute structured IDE tools. See the
> [Agentic Tools Guide](user_guide_agentic_tools.md) for consent, previews, cancellation,
> auditing, and results.

This guide details the operation of **Rad IA**'s chat interface, productivity shortcuts, multiple session management, and template backup/customization workflows.

---

## Accessibility and clipboard recovery

The chat follows the Windows reduced-motion preference automatically: animations, transitions and
smooth file navigation are disabled when reduced motion is requested. Existing controls and progress
text remain available. Decorative icons do not repeat the buttons' accessible names to screen readers.

Use **Copy Code** or the generator's copy button as usual. If clipboard access is denied or unavailable,
the chat shows a manual-copy hint and leaves the copy icon unchanged. Select the text and copy it
manually, or retry after clipboard access is restored. **Apply to Editor** and **View file code**
remain available. Chat and diff scripts load only from bundled local files; inline JavaScript is blocked.

## Choosing provider, model, and thinking effort

In the chat footer, the brain-icon button combines **Provider**, **Model**, and **Thinking**
in one menu. The summary shows current choices and truncates in narrow windows; its tooltip
keeps the full text. Open it to change provider, search models, or choose reasoning effort.
**Thinking** uses a horizontal bar with four stops: **Low**, **Medium** (the default), **High**,
and **Extra high**. Drag the thumb or use the arrow keys; **Home** selects Low and **End** selects
Extra high. The current level and its depth/latency description update while adjusting; releasing
the thumb or completing a keyboard adjustment commits the preference without sending a chat message.
The menu stays open while adjusting thinking. Choosing a model closes it; **Escape** also closes it
and returns focus to the button. The menu and thinking bar are disabled during a response.
External CLI executors continue to manage their own model.


### Narrow response picker

At widths up to **620 px**, the footer shows the model beside the brain icon. Up to **360 px**,
it shows only the brain icon. Hover or focus the button to inspect the full provider/model/effort
summary; its accessible name always retains the complete selection.

### Models grouped by provider

The model list groups configured providers alphabetically. Search matches provider and model names.
Choosing a model selects its provider and model together; browsing or filtering does not change
configuration. Inactive providers use their registered fallback catalogs; the selected provider
refreshes its models asynchronously. An empty catalog directs you to Settings.

Only the model list scrolls inside the menu. Search and the Thinking footer stay visible,
so you can adjust reasoning without returning to the end of a long catalog.


The response button summarizes the effective next message, including project, session, and request
overrides. Its tooltip names each setting source. Model choices update global defaults; Scope
overrides keep precedence until inherited again. External CLI routes show Model managed by CLI
instead of suggesting that the native provider model controls the executor.


Thinking availability follows the effective executor. Currently only Codex CLI receives this
preference; native providers and other CLI adapters leave the bar disabled with an explanation.
The summary then shows Thinking managed by route. The saved level is preserved when switching
routes. Codex model support is determined by the executor; conversational requests use Low
instead of the saved level. Enabling a provider does not imply reasoning-effort support.


The compact footer keeps Mode, the response picker, and More on one row. Advanced execution
settings start collapsed; More opens them and Less collapses them. Below 420 px, the ellipsis
icon retains the same tooltip and accessible name. Reduced footer padding leaves more room for
the prompt and conversation. In short windows, the response menu also reduces its spacing while
keeping search and Thinking outside the scrolling model list.

## Docking and undocking chat

Moving, resizing, or changing chat visibility updates the WebView2 position and visibility
without reloading an initialized page. If the IDE recreates the native window while docking,
only initialization for the current window may proceed; stale callbacks are discarded.
The panel remains identifiable when Delphi recreates its native window during desktop restoration
or docking. Use Delphi's window controls to move or dock it; no additional RadIA setting is required.
Saved history and the in-memory draft remain subject to the recovery limits described in this
guide. If content remains blank, close and reopen chat and inspect the logs.


## 1. Sidebar Chat Interface (WebView2)

Rad IA docks directly within the Delphi IDE sidebar, providing a modern chat panel powered by the **Microsoft Edge WebView2** engine.

*   **Smart Themes**: The interface automatically detects the active IDE theme (Light or Dark) and adapts its color scheme and styles to maintain visual harmony.
*   **Markdown & Syntax Highlighting**: AI responses support full Markdown formatting and Object Pascal-optimized syntax highlighting (using locally bundled Marked.js and Prism.js).
*   **Responsive dock**: The main row shows mode, provider, model, and **Effort**. **More** reveals
    the executor, CLI session, journey, scope, and effective route for advanced control. Both rows
    reorganize without horizontal scrolling when the panel becomes narrow.
*   **Panel recovery**: If WebView2 creation, navigation, or its process fails, RadIA attempts to
    recreate the panel up to twice per failure sequence. The draft, conversation position, and
    advanced-options visibility remain in memory only. Unsent text is never persisted to disk.
*   **Safe shutdown**: When the IDE closes, RadIA releases the panel and WebView2 controller before
    stopping the semantic engine and MCP server, then waits for background operations before Delphi
    unloads the package. No manual action is required.

If both attempts fail, close and reopen the panel. See
[Troubleshooting](troubleshooting_agentic_platform.md#chat-panel-and-webview2) before deleting
any cache.

---

## 2. Productivity Shortcuts in Chat

The Rad IA chat text input area features shortcuts designed to speed up prompt typing and navigation:

*   `Ctrl + Enter`: Sends the typed prompt to the active AI.
*   `Enter`: Inserts a line break in the current prompt.
*   Up Arrow `↑` / Down Arrow `↓`: Allows you to quickly navigate through the history of prompts you have typed and sent in this workspace session.
*   `/` (Slash) character: Opens the floating autocomplete popup listing registered slash command shortcuts.
*   Long chat lists, including selectors and the command popup, expose a visible scrollbar for
    navigation without a mouse wheel.

### Continue writing while RadIA works

During a response, the primary button remains **Cancel request** and a **+1** button appears. Write a
follow-up and select **+1**, or press `Ctrl + Enter`, to queue it for the current conversation. The
composer shows the count and a preview of the next message.

- up to five messages may wait;
- **Edit** returns the next message to the editor without losing the current draft;
- **Clear** discards the entire local queue;
- the next message is sent only after the current turn ends;
- provider, model, executor, and journey remain locked during the turn and are resolved again when
  the queued message is sent;
- the queue exists only in panel memory: it does not enter history before sending and does not
  survive closing or reloading chat.

---

## 3. Multiple Sessions & Persistent History

Rad IA organizes your work into persistent conversation sessions. History is saved locally in secure JSON files under `%APPDATA%\RadIA\sessions\`.

### Managing Conversations:
1.  **Collapsible Sidebar**: Click the menu (hamburger) icon in the upper-left corner of the chat to open the sessions sidebar.
2.  **Create New Chat**: Click the **[New Chat]** button to open a clean channel detached from previous conversations.
3.  **Rename Chat**: **Double-click inline** on the chat title in the sidebar to edit it, and press `Enter` to save the new name.
4.  **Delete Chat**: Click the trash icon next to the conversation title to remove it permanently from local history.
5.  **Safety Isolation**: The sessions sidebar and chat creation/deletion are dynamically disabled while an AI streaming response is actively transmission.

### CLI executor sessions

When chat uses an external CLI executor, each RadIA conversation separately preserves the identifier
needed to continue that conversation in the client. The composer shows **Session: Resume** when a
compatible link exists and **Session: New** when the next message will start a new external
conversation. Use **New CLI session** or `/cli new` to start over without deleting the visible RadIA
history. See [CLI executors](cli_executors.md) for limits and privacy.

### Journey shared with terminal and editor

Each conversation can keep a journey identity linked to the active project. The **Journey** button
shows **Link** or **Detach**, and the composer displays the shortened identifier. Switching the
conversation restores its journey without copying messages into the terminal or editor. Use
`/context`, `/context new`, `/context detach`, and `/context switch <id>` for the same keyboard-driven
actions. See [Shared context](shared_journey_context.md) for limits, privacy, and project isolation.

---

## 4. Exporting Conversations

You can save the history of any chat for documentation or team sharing:

1.  At the top of the active chat panel, click the **Export** button.
2.  Select the desired format:
    *   **Markdown (.md)**: Ideal for saving in Git repositories or internal wikis.
    *   **Standalone HTML**: Generates a complete HTML file with all CSS styles and Pascal syntax highlighting scripts embedded, allowing offline viewing of the formatted chat in any browser.

---

## 5. Template Library & Backups

Templates allow you to create custom shortcuts (Slash Commands) containing reusable instructions. Rad IA segregates native system templates from those created or modified by you.

### Managing Templates:
1.  In the Delphi IDE, navigate to **Tools -> Options -> Third Party -> Rad IA -> Templates**.
2.  On this screen, you will see the list of active templates. The origin indicator will show:
    *   `Default System (Read-Only)`: Integrated plugin templates.
    *   `Default System (Customized)`: Native templates that you edited (saved as local overlays).
    *   `User Custom`: New templates that you registered.
3.  **Restore Default**: If you modify a system template and wish to revert, select it and click **Restore Default** (the overlay will be deleted and the original prompt re-enabled).

### Backup (Export / Import):
*   **Export**: Click **Export** on the templates panel to save your entire active library (including new templates and overrides) to a JSON file.
*   **Import**: Click **Import** and select the backup JSON file. Rad IA will validate the schema and offer two integration choices:
    *   *Merge*: Adds the new overrides while preserving already configured local templates.
    *   *Overwrite*: Completely replaces the local library with the backup content.

> [!CAUTION]
> **Warning on Overwriting Templates:**
> The **Overwrite** option irreversibly deletes all your custom templates and new local commands that are not included in the imported backup JSON file. We strongly recommend making a safety export of your current library before executing an overwrite import.

---

## 6. Conversation-specific settings

Use **Settings > Scope** in the composer to apply a provider, model, executor, or limits only to the
current conversation. The `session` source confirms that the session overrides project and global
defaults. Use **Inherit** to restore one field or **Restore all inheritance** to clear the session.
`/scope session ...` provides the same keyboard flow. See
[Project, session, and request settings](hierarchical_settings.md).
