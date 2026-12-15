# Complete settings reference

This is the searchable source of truth for **Tools > Options > Rad IA**. Use `Ctrl+F` with the exact
tab, field, or button text. Secrets are stored with Windows DPAPI and must never be placed in prompts,
templates, logs, or screenshots. Saving provider settings refreshes models without restarting Delphi.

The terminal follows the IDE theme without additional configuration. Default text and background
change together; explicit ANSI colors remain unchanged. See [terminal appearance](../guides/terminal.md#appearance-and-readability).

Chat keeps its page when moving or resizing the window.
Its native panel identification is maintained when Delphi recreates the window; no additional
setting is needed. Use Delphi's window controls to move or dock the panel. See
[chat docking](../guides/user_guide_chat_sessions.md#docking-and-undocking-chat)
for blank-content recovery and in-memory state limits.


The brain-icon menu in the footer combines **Provider**, **Model**, and **Thinking**. See
[choosing a model](../guides/user_guide_chat_sessions.md#choosing-provider-model-and-thinking-effort).


The **Thinking** bar has four stops: **Low**, **Medium** (default), **High**, and **Extra high**.
Arrow keys adjust one level; Home/End select the endpoints. A change affects the next message and
does not send it. Unsupported provider/model effort behavior still follows the effective executor.

The response picker shows model + brain up to **620 px**, and only the brain up to **360 px**.
Its tooltip and accessible name retain the full provider/model/effort selection.

Models are grouped by configured provider; search matches both names. Selecting a model changes
the provider/model pair together. Inactive groups use registered fallback catalogs, not a network scan.

## Providers

| Option | When to use | Effect and care |
|---|---|---|
| API Key / Get API Key | To connect a cloud provider | The key authenticates calls and is DPAPI-protected; the link opens the official provider page. Billing remains with the provider. |
| Connection Method | To choose **API Key (BYOK)** or **ChatGPT Pro via Codex CLI** | API key uses HTTP and API Platform billing. ChatGPT Pro uses the Codex CLI session and quota, including with RadIA native orchestration. Legacy OAuth settings migrate automatically. |
| Configure Codex CLI login | Before using ChatGPT Pro | Opens Codex under **CLI & MCP**, where **Start login**, **Logout**, and **Diagnose** control and verify the shared session. |
| Sign In / Sign Out | To start or end a supported web session | Uses the provider's official authorization flow and updates the local session. |
| Custom Base URL | Only for an OpenAI-compatible endpoint | Empty uses OpenAI. Include `/v1` when required. Do not send secrets to an untrusted endpoint. |
| Server URL | For Ollama or LM Studio | Enter scheme, host, and port. Use HTTP only on loopback or trusted networks. These providers need no cloud key or CLI. |
| Temperature | To control output variation | Lower is more deterministic. Smart Parameters can manage this value. |
| Max Output Tokens | To explicitly cap one response | Empty by default: RadIA imposes no limit and uses the provider default. It is neither the context window nor a billing cap. |
| Timeout | To bound provider waiting | Cancels local waiting and does not alter remote limits. |
| GitHub User Token | When an existing Copilot token is available | Stored with DPAPI; use only the current user's token. |
| Connect GitHub Account | To use GitHub device flow | Opens official authorization and stores the resulting token. |
| Import from VS Code | When VS Code already has compatible credentials | Imports without modifying VS Code settings. |
| Azure Endpoint / Deployment / API Version | When using Azure OpenAI | Use the full resource URL, the Azure deployment name, and a version supported by that resource. |
| AWS Access Key / Secret / Session Token / Region | When using Bedrock | Use least privilege. Session token is required for temporary credentials; region must expose the model. |
| IAM Console | To inspect AWS permissions | Opens AWS; RadIA never changes IAM policies. |

Claude, DeepSeek, Groq, OpenRouter, Alibaba Qwen, and Mistral use their API key and the common
advanced settings above. Provider account, region, plan, and permissions determine model availability.

For Claude 5 models, RadIA does not send `temperature`, `top_p`, or `top_k` because Anthropic rejects
non-default sampling parameters on these models. Use system prompt instructions to guide style,
creativity, or determinism when working with Claude. On the Claude tab, the temperature field is
disabled and kept only as a legacy local value.

### Discovery and fallback models

When a provider is saved or selected, RadIA requests the current list from a compatible transport
and refreshes it without restarting Delphi. If discovery is unavailable or fails, RadIA uses the
fallbacks below. They do not guarantee access: account, plan, region, and endpoint still determine
which models can be called.

| Provider | Distributed fallbacks |
|---|---|
| Google Gemini | `gemini-3.6-flash`, `gemini-3.5-flash`, `gemini-3.5-flash-lite` |
| OpenAI | `gpt-5.6-terra`, `gpt-5.6-sol`, `gpt-5.6-luna` |
| Anthropic Claude | `claude-sonnet-5`, `claude-opus-5`, `claude-fable-5` |
| DeepSeek | `deepseek-chat`, `deepseek-reasoning` |
| Groq | `llama-3.3-70b-versatile`, `mixtral-8x7b-32768`, `gemma2-9b-it` |
| OpenRouter | `google/gemini-2.5-pro`, `meta-llama/llama-3.3-70b-instruct`, `deepseek/deepseek-r1` |
| Alibaba Qwen | `qwen2.5-coder-32b-instruct`, `qwen2.5-coder-7b-instruct`, `qwen2.5-plus` |
| Mistral AI | `codestral-latest`, `mistral-large-latest`, `open-codestral-7b` |

Ollama and LM Studio always reflect the configured server. Azure uses deployment names, and
Bedrock depends on model IDs enabled in the region. If the list remains empty, validate credentials,
endpoint, and permissions; do not restart the IDE as the first recovery step.

## General / Logs

The default is **Automatic**. Select **None** to remove the language instruction.
The preference is now independent of the Delphi version: users who disabled version injection
also receive the language instruction while **Automatic** remains selected.


| Option | When to use | Effect and care |
|---|---|---|
| Auto (Smart Parameters) | Recommended by default | Chooses provider parameters that were not explicitly set. |
| Inject Delphi version in prompt | For version-sensitive code | Adds the active Delphi version to reduce incompatible output. |
| Preferred response language | When choosing the reply language | Automatic follows the Windows display language; None adds no language instruction; named options always request that language. |
| Prefer concise AI responses | For shorter defaults | Explicit requests can still ask for details. |
| Enable logging | While diagnosing a problem | Writes sanitized local diagnostics. |
| Native agent metrics in the log | When diagnosing latency or token consumption | With **Enable logging** on, `AgentMetrics` events record character counts, provider-reported tokens, duration, first-decision latency, outcome, and decision kind. They exclude prompts, code, arguments, and results. |
| Log Folder Path / `...` | To select log storage | Choose a writable folder not shared with untrusted users. |
| Max Log File Size | To control disk use | Limits logs, not model responses. |
| Enable local token quota | To track a local monthly budget | When disabled, the agent has no local per-run token budget. Progress-checked step windows, duration, and loop protection remain independent. Provider limits still apply. |
| Monthly Token Limit / Used Tokens | To configure and inspect local tracking | Usage is an estimate and may differ from provider accounting. |
| Reset Usage | To restart local tracking | Resets only the local counter. |
| Agent result compaction profile | To balance savings and diagnosis | `Balanced` is the default; `Conservative` keeps a larger margin; `Off` restores complete context. It does not alter checkpoints or tool results. |
| Maximum agent decision context characters | When the model window or journey requires a different limit | Accepts 16,000–1,000,000; default 120,000. Four recent steps and up to 32 bounded references to successful evidence are sent; omitted results remain recoverable. |

For native execution with the default contract, an explicit editor-only objective such as
"do not save to disk" disables automatic build validation. Explicit caller contracts take precedence.
Pure analysis needs no compiler diagnostics or build unless explicitly requested. The build requirement
validates mutations; its presence alone does not turn analysis into a build task.
Retained benchmark reports can be rebuilt offline without model or IDE calls. Failed requests remain
visible and unavailable token usage stays unknown; see the [compaction guide](../guides/agent_result_compaction.md).

## Security & Consent

| Option | When to use | Effect and care |
|---|---|---|
| Consent dialog timeout | To adjust decision time | Accepts 15–600 seconds. Expiration cancels and never approves. |
| Show tool arguments | Recommended for review | Shows sanitized JSON before approval. |
| Permission reuse level | To choose how broadly approval may be reused | `Strict` asks every time; `Tool` remembers only the exact tool; `Category` remembers the same risk category; `Trusted` covers safe tools in the same project, source, scope, and session. The default is `Category`. |
| Session permission for reversible writes | During trusted repeated edits | Offers **Allow session** to compatible tools with the same origin, project, scope, and risk. |
| Session permission for structural writes | During a trusted structural journey | Lets compatible preview, creation, and opening steps share approval; enabled by default. |
| Session permission for build/tests/execution | For repeated validation | Shares approval only within the execution category; enabled by default. |
| Revoke session permissions | After a task or when scope is uncertain | Immediately clears remembered permissions for the current IDE session. |

`Trusted` never covers destructive, sensitive, `ConsentEveryTime`, or AI control-file operations.
All remembered grants expire when the IDE closes.

## Knowledge & Embeddings

| Option | When to use | Effect and care |
|---|---|---|
| Enable local semantic project knowledge | For semantic project search | Builds a reconstructable local index without network access. |
| Include approved run summaries | To recover approved decisions | Includes up to 50 redacted summaries from the last 30 days, isolated by project and reviewable through local search. Tool arguments and results never enter. |
| Excluded file/project fragments | To omit sensitive, generated, or third-party areas | Semicolon-separated name or path fragments. |
| Use a remote embedding provider | When remote vectors are required | Sends nothing until separate consent and valid settings exist. |
| Consent to sending bounded project text | After reviewing endpoint and policy | Authorizes bounded transmission and can be revoked by clearing it. |
| Embedding endpoint / model / API key | To configure remote embeddings | HTTPS or loopback HTTP only; the key is DPAPI-protected. |
| Dimensions / timeout / maximum input | For compatibility and bounds | Dimension must match the model; timeout bounds waiting; input bounds sent text. |

## Editor Assistance

| Option | When to use | Effect and care |
|---|---|---|
| Enable ghost text (inline completion) | For suggestions while editing | Sends bounded context to the configured inline provider/model or, when empty, the active global provider/model. Uses dedicated FIM by capability and explicit fallback otherwise. |
| Idle delay | To balance speed and request volume | Accepts 250–5000 ms; lower requests earlier. |
| Excluded languages/files/projects | To suppress inline requests | Semicolon-separated language, name, or path fragments. |
| RadIA shortcut profile | To customize completion, terminal, and block review | Use semicolon-separated `action=shortcut` entries. In addition to `request`, `accept`, `nextWord`, `alternative`, `completionNext`, `completionPrevious`, `reject`, and `terminal`, it accepts `reviewAccept`, `reviewReject`, `reviewNext`, `reviewPrevious`, `reviewEdit`, `reviewExplain`, `reviewApply`, and `reviewClear`. Legacy profiles inherit new defaults and conflicts are validated on save. |
| Show Inline Completion Route Status | To understand the latest request | In the editor Rad IA menu or Tools, reports route, provider, model, latency, and fallback reason without exposing code. |
| Show Semantic Editor Context | To inspect context before submission | In the editor Rad IA menu or Tools, shows the unit, symbol at the cursor, imports, and nearby declarations; it is read-only and does not change the buffer. |

See the [security model](tool_security_model.md) for risk classes and consent scope.

The same dialog serves chat, native agent, MCP, and terminal. **Source** identifies the surface,
arguments are redacted before display, and concurrent requests wait only for the configured timeout.
Sensitive tools remain denied unless their contract requires `ConsentEveryTime`; that exception can
never create a session permission.
Files that control other AI tools, including `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `default.rules`,
and content under `.codex`, `.claude`, `.gemini`, `.copilot`, or `.github/skills`, always require a
fresh write confirmation. Session permission is never reused for these files.

## CLI & MCP

CLI and MCP are independent. Native orchestration needs no CLI for API-key or local providers. MCP
allows an external client to use RadIA's protected tool registry.
The **CLI & MCP** and **External CLI clients** parent nodes show guidance only. Use **Chat
Orchestration** to choose native or external CLI execution, a specific client to configure its
installation, or **MCP Connection** to configure MCP connectivity only.
Use **External MCP Servers** for the inverse flow: consuming local servers inside RadIA.

| Option | When to use | Effect and care |
|---|---|---|
| Chat executor | To choose native or external orchestration | Native uses RadIA; external delegates the objective to the selected CLI. |
| CLI client | To diagnose, install, or use an external CLI | Selects Codex, Claude, Gemini, or Copilot and its MCP profile. |
| CLI executable override | For a portable CLI or one outside PATH | Full `.exe`, `.cmd`, or `.bat` path shared by diagnosis and execution. |
| Browse | To select an existing CLI | A self-contained executable does not require Node.js/npm. |
| Diagnose | After install, path selection, or login | Resolves path, version, and authentication when supported. |
| Install/Update channel | When no usable executable exists | Shows official package, command, and prerequisites and runs only after confirmation. |
| Manual steps | When automation is not wanted or failed | Copies the official URL, complete command, expected names, and portable alternative. |
| Start login | After detection and before authenticated use | Opens a visible login terminal and repeats diagnosis when it closes. |
| MCP client configuration | For advanced path override | Full JSON/TOML path; the client default is detected automatically. |
| RadIA MCP bridge | Only after moving or repairing installation | Installed beside the BPL; no separate bridge download is required. |
| Preview | Before connecting | Shows proposed content without writing. |
| Connect / Repair | To add or fix the managed entry | Confirms, creates a versioned backup, writes, and verifies. It refuses to replace an unmanaged `radia` entry. |
| Disconnect | To remove integration | Removes only the RadIA-managed entry. |
| Test Handshake | After connecting | Runs `initialize`, `ping`, and `tools/list` without changing the project. |

The **MCP connection** block is explicitly independent from the chat executor. Sanitized setup and
repair history is stored at `%USERPROFILE%\RadIA\cli-mcp-setup-history.jsonl`.

### External MCP Servers

This page manages servers consumed by RadIA as a client. It is independent from the bridge that
exposes IDE tools to CLIs. Server and grant edits remain in a local preview until **Apply**; the
global **Save** button for other settings does not replace this confirmation.

| Option | When to use | Effect and care |
|---|---|---|
| Servers | To select an existing configuration | Shows only friendly name and ID; commands, arguments, and paths never enter `/status`. |
| Stable ID | When adding a server | Defines the `mcp.<server>.*` namespace; use letters, numbers, hyphens, or underscores. |
| Display name | To aid recognition | Visual name with no protocol effect. |
| Executable or command | To select a local server | Point to an existing executable or command; RadIA neither requires npm nor silently downloads dependencies. |
| Arguments | When the server requires parameters | One literal argument per line, with no shell expansion. |
| Working directory | When the process needs a starting directory | Must be absolute and remains protected inside the DPAPI snapshot. |
| Timeout | To bound connection and calls | Accepts 1,000 through 600,000 ms. |
| Enable this server | To activate or pause | A disabled server remains saved but starts no process and publishes no content. |
| Add / Update | After reviewing fields | Changes only the pending preview. |
| Remove | To delete a server | Confirms removal and removes that server's grants from the preview. |
| Test | Before saving | Connects and discovers tools, resources, and prompts without publishing tools or changing the file. |
| Import | To reuse existing JSON | Reads `mcpServers` or `servers`, validates the whole file, and merges only into the preview. |
| Tool grants | To authorize a discovered tool | Without an explicit grant, a tool never enters the shared registry. |
| Risk | When creating the grant | Local classification governs consent; server annotations cannot lower it. |
| Path arguments | When JSON arguments contain paths | Comma-separated names remain confined to the active project. |
| Ask on every call | To require recurring confirmation | Ignores remembered session decisions for that tool. |
| Allow non-path-limited access | Only when no path can be confined | This is an explicit authorization; review it carefully before applying. |
| Apply | After reviewing servers and grants | Shows counts, confirms, protects with DPAPI, and refreshes without restart. |
| Refresh | To reconnect the saved snapshot | Discards pending preview and refreshes discovery in the background without restarting Delphi. |

If **Apply** or **Refresh** fails, the previous runtime remains active and the page reports an
actionable recovery. Use `/status mcp` for sanitized counts and `/doctor` for the next action.

### Guided flow and recovery

| Situation | What RadIA does | How to continue |
|---|---|---|
| Everything is configured | Detects path, version, and available authentication; installs nothing. | Use the executor or test the MCP handshake. |
| CLI is missing | Offers the official channel after showing command, source, and prerequisites. | Approve it or use **Browse...** for an existing executable. |
| Node.js/npm is missing | Uses WinGet directly for Codex and Claude; offers Node.js LTS only when the selected CLI actually requires npm, such as Gemini. | Shows the channel and command, requests consent, and revalidates after installation. |
| User declines | Makes no change. | Use **Manual steps**, **Browse...**, or keep native orchestration. |
| Installation fails | Shows actionable guidance, keeps output visible, and stores sanitized metadata. | Fix the reported cause, run **Diagnose**, and resume. |
| Manual installation | Searches override, `PATH`, npm, Node.js, and WinGet links. | Click **Diagnose**; Delphi does not need a restart. |
| MCP configuration is invalid | Does not overwrite the file and disables writes. | Fix the indicated file and create a new **Preview**. |
| First MCP setup | Shows a preview, requests consent, backs up, verifies, and enables handshake. | Run **Connect / Repair**, then **Test Handshake**. |

Cancelling or declining leaves the environment unchanged and keeps a visible alternative.

See [native and CLI executors](../guides/cli_executors.md) and [MCP integration](../guides/mcp_integration_guide.md).

## Effective settings by scope

The **Settings > Scope** button is in the chat composer rather than the global options window. It can
override provider, model, executor, maximum tokens, timeout, and agent budget for the active project,
current session, or next request only. Every row exposes **Source**, **Apply**, and **Inherit**;
**Restore all inheritance** clears the selected level. Credentials remain global.
**Export scope...** writes a sanitized project or session JSON only after explicit user selection;
the project path and secrets are excluded.

The same controls are available through `/scope`, while `/status settings` verifies the result. The
model list and effective route refresh without restarting Delphi. See
[Project, session, and request settings](../guides/hierarchical_settings.md) for precedence, formats,
persistence, and recovery.

## Memory Diagnostics

| Option | When to use | Effect and care |
|---|---|---|
| FastMM5 root / Browse | For dynamic memory investigation | Select the user-supplied directory containing `FastMM5.pas`; RadIA does not download or redistribute it. |
| License confirmation | Before using FastMM5 | Confirms that the user supplied it under its own license. |
| Validate installation | After selecting the root | Checks the layout without modifying the active project. |

See the [FastMM5 memory diagnostics guide](../guides/fastmm5_diagnostic_session.md).

## System

**System Prompt** supplies stable instructions to new conversations. Use it for language,
architecture, or lasting constraints. Keep secrets and temporary task details out of it.

## Templates

| Option | When to use | Effect and care |
|---|---|---|
| New / Delete | To create or remove a reusable prompt | Deletion asks for confirmation; defaults can be restored. |
| Name / Description | To identify purpose and expected output | Use a unique name and actionable description. |
| Slash Command | To invoke the template in chat | Must start with `/`, be unique, and not collide with built-ins. |
| Template | To define reusable content | Placeholders are allowed; secrets are not. |
| Generate Complete Project | For multi-file output | Enables project-generation review handling. |
| Save Template | After reviewing content | Validates and persists it. |
| Export / Import | For backup or controlled sharing | Review imported content; merge preserves existing entries. |
| Restore Defaults | To recover distributed templates | Overwrites changed defaults after confirmation. |

For guided usage, return to the [user manual](../guides/user_manual.md). For scoped overrides, see
[project, session, and request settings](../guides/hierarchical_settings.md). For failures, use
[troubleshooting](../guides/troubleshooting_agentic_platform.md).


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

Usage diagnostics distinguish the local response cache from the provider prefix cache. A new Codex CLI
response, including a recovered session, reports its provider token usage and is not a local cache hit.
With ChatGPT Pro via Codex CLI, **Cancel** stops the current request's process tree and discards late
output, including native agent decisions. Known provider-reported usage remains recorded; usage not
reported before cancellation remains unavailable. Applied edits are not undone. See the
[CLI guide](../guides/cli_executors.md) before retrying.
Benchmark prefix-cache counts do not mean that the response avoided a provider request. See the
[result compaction guide](../guides/agent_result_compaction.md) for diagnostic fields and measurement limits.

The chat and diff views run bundled local scripts under a Content Security Policy that blocks inline
JavaScript and remote connections. Copy, apply, and file navigation work through registered controls.
Decorative icons are hidden from screen readers; the buttons retain their accessible names.
When Windows requests reduced motion, chat animations, transitions, and smooth file navigation are
disabled automatically. There is no separate RadIA setting. If clipboard access fails, the chat
shows a hint to select the text and copy it manually without displaying a success checkmark. See the
[chat guide](../guides/user_guide_chat_sessions.md) for recovery.
