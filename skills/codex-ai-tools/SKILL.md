---
name: codex-ai-tools
description: >
  Dispatch an OpenAI Codex agent by tier (junior, mid-level, senior) or explicit model
  and effort, via the codex CLI or the harness subagent API. Use for
  /codex-ai-tools to execute delegated coding, research, or operational tasks.
argument-hint: "[tier | [model] [effort]] <task description>"
---

<skill name="codex-ai-tools">
  <overview>
    Dispatch one OpenAI Codex agent, from a clean context, on the model and effort of a tier or of the request.
  </overview>

  <session_workflow>
    <step id="1" name="resolve">
      Resolve {MODEL}, {EFFORT}, and {TASK_PROMPT}; derive kebab-case {TOPIC}. Precedence per field (model, effort): explicit request, then the `codex` row for the tier in the local config `$HOME/.config/ai-tools/model-tiers.md` (Windows: `%USERPROFILE%\.config\ai-tools\model-tiers.md`; read from disk when present), then the table below as fallback; nothing given selects `mid-level`. If a local config row is malformed, report it and fall back to the built-in row for that tier only. Keep built-in aliases authoritative (`astra` -> `gpt-6.3-astra`, `sol` -> `gpt-6.2-sol`, `terra` -> `gpt-6.1-terra`, `luna` -> `gpt-6-luna`) and re-check effort compatibility after resolving model and effort.
      | Tier | Model | Effort |
      |---|---|---|
      | `junior` | `gpt-6-luna` | `medium` |
      | `mid-level` | `gpt-6.1-terra` | `medium` |
      | `senior` | `gpt-6.2-sol` | `high` |
      Models: `gpt-6.3-astra` (`astra`), `gpt-6.2-astra`, `gpt-6.2-sol` (`sol`), `gpt-6.1-terra` (`terra`), `gpt-6.1-sol`, `gpt-6-astra`, `gpt-6-sol`, `gpt-6-luna` (`luna`), `gpt-5.6-luna`, or a full identifier; treat any catalog in the local config as additive hints and check an unknown identifier against `codex debug models` before rejecting. Efforts: `low`, `medium` (`med`), `high` (`hi`), `xhigh`, `max`, `ultra` (not on `luna` models), `persistent` (`gpt-6.3-astra` only).
    </step>

    <step id="2" name="guardrail">
      Present each destructive action in the task as an explicit approval request per `<security_guardrails>`, stating command, scope, reason, and blast radius; run it only after approval.
    </step>

    <step id="3" name="dispatch">
      From the workspace root (`git rev-parse --show-toplevel`, else `.`), use the first level available, saving output to `${TMPDIR:-/tmp}/ai-tools/{TOPIC}.md`:
      1. CLI: execute directly assuming it exists (no pre-checks). If command is not found (exit 127), search PATH, `~/.local/bin/codex`, or `which codex` and retry with the resolved path; advance to level 2 only if missing: `codex exec -m "{MODEL}" --effort "{EFFORT}" -C "." --skip-git-repo-check --dangerously-bypass-approvals-and-sandbox -o "${TMPDIR:-/tmp}/ai-tools/{TOPIC}.md" "{TASK_PROMPT}"`. For a read-only task, replace `--dangerously-bypass-approvals-and-sandbox` with `-s read-only`.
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
      <job>Default worker: run read-only codex commands and collect output.</job>
      <input>
        <commands>{COMMANDS}</commands>
        <topic>{TOPIC}</topic>
      </input>
      <instructions>
        Execute the read-only codex queries listed in {COMMANDS}.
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
