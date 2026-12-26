---
name: copilot-ai-tools
description: >
  Dispatch a GitHub Copilot agent by tier (junior, mid-level, senior) or explicit model
  and effort, via the copilot CLI or the harness subagent API. Use for
  /copilot-ai-tools to execute delegated coding, research, or operational tasks.
argument-hint: "[tier | [model] [effort]] <task description>"
---

<skill name="copilot-ai-tools">
  <overview>
    Dispatch one GitHub Copilot agent, from a clean context, on the model and effort of a tier or of the request.
  </overview>

  <session_workflow>
    <step id="1" name="resolve">
      Resolve {MODEL}, {EFFORT}, and {TASK_PROMPT}; derive kebab-case {TOPIC}. Precedence per field (model, effort): explicit request, then the `copilot` row for the tier in the local config `$HOME/.config/ai-tools/model-tiers.md` (Windows: `%USERPROFILE%\.config\ai-tools\model-tiers.md`; read from disk when present), then the table below as fallback; nothing given selects `mid-level`. If a local config row is malformed, report it and fall back to the built-in row for that tier only. Re-check effort compatibility after resolving model and effort.
      | Tier | Model | Effort |
      |---|---|---|
      | `junior` | `gpt-6-luna` | `medium` |
      | `mid-level` | `gemini-helium` | `high` |
      | `senior` | `claude-opus-5.6` | `high` |
      Models: `gpt-6-luna`, `gpt-6.1-terra`, `gpt-6.2-sol`, `gpt-6.3-astra`, `gemini-helium`, `gemini-4-carbon`, `gemini-4-neon`, `gemini-4-hydrogen`, `claude-haiku-5.5`, `claude-sonnet-5.6`, `claude-opus-5.6` (may require plan or enterprise enablement; Pro fallback: `claude-sonnet-5.6` or `gpt-6.2-sol`), `claude-fable-5.2`, `mai-code-2`, `mai-code-2-flash`, `kimi-k3.1-pro`, `auto`, or a full identifier; treat any catalog in the local config as additive hints without rejecting newer CLI-accepted identifiers. Efforts: `low`, `medium` (`med`), `high` (`hi`), `xhigh`, `max` (omit `--effort` if the CLI rejects configurable reasoning for that model, such as Gemini models).
    </step>

    <step id="2" name="guardrail">
      Present each destructive action in the task as an explicit approval request per `<security_guardrails>`, stating command, scope, reason, and blast radius; run it only after approval.
    </step>

    <step id="3" name="dispatch">
      From the workspace root (`git rev-parse --show-toplevel`, else `.`), use the first level available, saving output to `${TMPDIR:-/tmp}/ai-tools/{TOPIC}.md`:
      1. CLI: execute directly assuming it exists (no pre-checks), with stdin closed (`</dev/null`): `copilot -p "{TASK_PROMPT}" --model "{MODEL}" --effort "{EFFORT}" --yolo </dev/null`. If command is not found (exit 127), search PATH, `~/.local/bin/copilot`, or `which copilot` and retry with the resolved path; treat installer shims (e.g. `/usr/bin/copilot` exiting 127 or printing `GitHub Copilot CLI was not found` or `Install GitHub Copilot CLI?`) as unavailable and advance to level 2 instead of looping or installing. If the CLI rejects `--effort` for `{MODEL}`, retry once without `--effort` and note the omission.
      2. Harness API: without the CLI, spawn a subagent via the harness native API, setting {MODEL} and {EFFORT}.
      3. Closest match: when that API cannot set them, pick the nearest model and effort it offers.
      Send bulk CLI inspection to `<template role="mechanical-discovery">`, substituting {COMMANDS} and {TOPIC}.
    </step>

    <step id="4" name="report">
      In chat (user's language): dispatch level, model and effort used (naming any substitution), one-line outcome, changed files, and the output path.
    </step>
  </session_workflow>

  <dispatch_templates>
    <template role="mechanical-discovery" executor="default-worker">
      <job>Default worker: run read-only copilot commands and collect output.</job>
      <input>
        <commands>{COMMANDS}</commands>
        <topic>{TOPIC}</topic>
      </input>
      <instructions>
        Execute the read-only copilot queries listed in {COMMANDS}.
        Write formatted command outputs to ${TMPDIR:-/tmp}/ai-tools/{TOPIC}.md.
        Return command list, exit codes, and output path.
      </instructions>
      <constraints>
        <constraint>Read-only queries only. Never execute mutating commands.</constraint>
      </constraints>
    </template>
  </dispatch_templates>

  <boundaries>
    <rule id="token-economy">Pass repository paths in {TASK_PROMPT}, not file contents; state goals and constraints plainly and let the effort regulate depth.</rule>
    <rule id="protocol-source">Follow user-wide `<user_interaction>` and `<security_guardrails>`. A repository `AGENTS.md` or `README.md` still overrides those rules there.</rule>
  </boundaries>
</skill>
