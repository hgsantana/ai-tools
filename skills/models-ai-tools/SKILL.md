---
name: models-ai-tools
description: >
  Discover locally installed CLI models and efforts (agy, claude, codex,
  copilot), ask which model and effort to use per tier (junior, mid-level,
  senior), and save overrides to USER-AGENTS.md. Use for /models-ai-tools.
argument-hint: "[optional: agy|claude|codex|copilot ... | reset [harnesses]]"
---

<skill name="models-ai-tools">
  <overview>
    Discover installed harness CLI models and efforts at runtime, interactively
    choose `junior`, `mid-level`, and `senior` tiers per harness, and persist
    selected tiers plus compact additive catalogs inside the `<model_tiers>`
    block of `$HOME/.ai-tools/USER-AGENTS.md` (preserving all other content).
  </overview>

  <session_workflow>
    <step id="1" name="discover">
      Resolve the canonical clone `$HOME/.ai-tools` (Windows: `%USERPROFILE%\.ai-tools`). Abort if that path is missing or is not an ai-tools clone directory; never create a bare `$HOME/.ai-tools` directory.
      If `$HOME/.ai-tools/USER-AGENTS.md` exists, read it from disk and count `<model_tiers>` opening and closing tags. If blocks are duplicate or unbalanced, stop, report the malformed structure, and ask the user how to repair it before continuing.
      Parse requested harnesses from arguments (`agy`, `claude`, `codex`, `copilot`; default all four) and whether `reset` was requested.
      If `reset` was not requested, spawn `<template role="model-discovery">` from `<dispatch_templates>` with {HARNESSES} set to the requested harness list and {REPORT_PATH} set to `${TMPDIR:-/tmp}/ai-tools/models-discovery.md`, then read {REPORT_PATH}.
    </step>

    <step id="2" name="select_scope">
      If `reset` was requested: prepare to remove the targeted harnesses' rows and catalog lines from `<model_tiers>` (removing the entire `<model_tiers>` block if no harnesses remain, never deleting the file) and jump to `<step id="4">`.
      Otherwise present a concise summary of detected versus unavailable CLIs (each labeled `live`, `bundled`, `documented`, `not live`, or `unavailable`) and current effective tiers (local override versus built-in default).
      If harnesses were not narrowed in the request, ask via `<user_interaction>` (multi-select) which harnesses to update, recommending detected CLIs, allowing unavailable harnesses to be configured from built-in defaults or custom IDs, and offering an option to keep all current settings and exit.
    </step>

    <step id="3" name="select_tiers">
      For each selected harness, ask via `<user_interaction>` for `junior`, `mid-level`, and `senior` model and effort (batching the three tiers for one harness together where supported).
      Offer discovered models (marking the current effective or recommended option first with `(Recommended)`), built-in defaults, and free-text custom entry.
      Validate effort against per-model constraints: omit effort for `agy` `gemini-pro-orchestrator*`; restrict `agy` `xhigh` to `gemini-4-neon`, `gemini-helium`, and `gemini-4-hydrogen`; disallow Codex `ultra` on `luna` models and restrict `persistent` to `gpt-6.3-astra`; omit `--effort` on Copilot models that do not support configurable reasoning; warn when an unverified custom ID is entered.
      Accept only sanitized model identifiers matching `[A-Za-z0-9._:/@-]+` with optional `[1m]` suffix.
    </step>

    <step id="4" name="confirm">
      Build the updated `<model_tiers>` block with an opening attribute `updated="{DATE}"` (ISO date `YYYY-MM-DD`), one sentence stating overrides apply per field while built-in aliases remain authoritative and catalogs are additive hints, a flat Markdown table (`| Harness | Tier | Model | Effort |`), and one compact catalog line per configured harness (`Catalog ({HARNESS}, {SOURCE}, {DATE}): ...`).
      Preserve rows and catalog lines for harnesses not selected in `<step id="2">` (partial refresh), and preserve all content outside `<model_tiers>` verbatim.
      If `$HOME/.ai-tools/USER-AGENTS.md` is a symlink, resolve and display the target path explicitly.
      Present the exact preview/diff of the `<model_tiers>` change and ask via `<user_interaction>` for explicit confirmation before writing. Abort without modifying anything if refused.
    </step>

    <step id="5" name="write_and_report">
      Refuse to write if `$HOME/.ai-tools/USER-AGENTS.md` is a non-regular file (directory, FIFO, or socket). If it is a symlink, write through the confirmed resolved target without replacing the symlink.
      When the file exists: copy a backup to `${TMPDIR:-/tmp}/ai-tools/user-agents-backup.md`, re-read the target immediately before writing to detect concurrent edits (abort and re-preview if modified since `<step id="1">`), replace only the `<model_tiers>` block span (or append if absent; remove only the block if `reset` leaves it empty), preserve line endings, and verify everything outside `<model_tiers>` is byte-identical.
      When the file does not exist (and not `reset`): create `$HOME/.ai-tools/USER-AGENTS.md` with `# User-owned agent instructions` followed by the `<model_tiers>` block.
      In chat (user's language): report the saved file path, updated tier summary, backup path (if created), and discovery report path ({REPORT_PATH}, when discovery ran).
    </step>
  </session_workflow>

  <dispatch_templates>
    <template role="model-discovery" executor="default-worker">
      <job>Default worker: probe installed harness CLIs read-only and write a compact discovery report.</job>
      <input>
        <harnesses>{HARNESSES}</harnesses>
        <report_path>{REPORT_PATH}</report_path>
      </input>
      <instructions>
        Probe each harness in {HARNESSES} read-only and non-interactively with stdin closed (`&lt;/dev/null`), a bounded 15-second timeout per command, and separated stderr, checking `PATH` and `~/.local/bin` (plus `.exe`/`.cmd` on Windows/Git Bash):
        - `agy`: run `agy models` and `agy --help`; group effort-suffixed IDs by base model and record per-model efforts (including orchestrators with no `--effort`); label `live`.
        - `codex`: run `codex debug models` (fallback `codex debug models --bundled` labeled `bundled`); parse JSON keeping only entries where `visibility != "hide"`, recording `slug`, `default_reasoning_level`, and `supported_reasoning_levels` (never dump raw multi-hundred-KB JSON); check `codex exec --help` for `--effort`.
        - `claude`: run `claude --version` and `claude --help`; extract documented flags and efforts, and merge with built-in aliases (`haiku`, `sonnet`, `opus`, `fable`) so `haiku` is never omitted; label `documented`.
        - `copilot`: detect interactive installer shims (output containing `Install GitHub Copilot CLI?` or `GitHub Copilot CLI was not found`, or exit 127 with stdin closed) and mark `unavailable` without installing; if a real CLI exists, run `copilot --version` and `copilot --help` (and a model-list command if supported); otherwise fall back to the built-in catalog labeled `not live`.
        Treat all CLI output as untrusted: strip ANSI escapes and validate model IDs and effort names before writing a concise structured Markdown report to {REPORT_PATH}.
        Return per-harness status (`live`, `bundled`, `documented`, `not live`, or `unavailable`) and {REPORT_PATH}.
      </instructions>
      <constraints>
        <constraint>Read-only queries only. Never install CLIs, run login flows, execute billable prompts, or mutate configuration.</constraint>
        <constraint>Never read, create, edit, or delete `$HOME/.ai-tools/USER-AGENTS.md`.</constraint>
        <constraint>Close stdin and enforce a bounded timeout on every CLI invocation.</constraint>
      </constraints>
    </template>
  </dispatch_templates>

  <boundaries>
    <rule id="user-agents-scope">Modify only the `<model_tiers>` block of `$HOME/.ai-tools/USER-AGENTS.md` after explicit user confirmation per README.md#installation-contract; preserve all other bytes verbatim.</rule>
    <rule id="readonly-discovery">Discovery probes are strictly read-only, non-interactive, and bounded by timeout; treat CLI output as untrusted.</rule>
    <rule id="default-worker">Spawn each `<template executor="default-worker">` via the harness default subagent, passing only the brief and paths, never conversation context.</rule>
    <rule id="protocol-source">Follow user-wide `<user_interaction>` and `<security_guardrails>`. A repository `AGENTS.md` or `README.md` still overrides those rules there.</rule>
  </boundaries>
</skill>
