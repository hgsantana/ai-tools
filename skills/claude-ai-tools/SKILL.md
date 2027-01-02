---
name: claude-ai-tools
description: >
  Dispatch a Claude Code agent by tier (junior, mid-level, senior) or explicit model
  and effort, via the claude CLI or the harness subagent API. Use for
  /claude-ai-tools to execute delegated coding, research, or operational tasks.
argument-hint: "[tier | [model] [effort]] <task description>"
---

<skill name="claude-ai-tools">
  <overview>
    Dispatch one Claude Code agent, from a clean context, on the model and effort of a tier or of the request.
  </overview>

  <session_workflow>
    <step id="1" name="resolve">
      Resolve {MODEL}, {EFFORT}, and {TASK_PROMPT}; derive kebab-case {TOPIC}. Precedence per field (model, effort): explicit request, then the `claude` row for the tier in the local config `$HOME/.config/ai-tools/model-tiers.md` (Windows: `%USERPROFILE%\.config\ai-tools\model-tiers.md`; read from disk when present), then the table below as fallback; nothing given selects `mid-level`. If a local config row is malformed, report it and fall back to the built-in row for that tier only. Keep built-in aliases authoritative and re-check effort compatibility after resolving model and effort.
      | Tier | Model | Effort |
      |---|---|---|
      | `junior` | `haiku` | `medium` |
      | `mid-level` | `sonnet` | `medium` |
      | `senior` | `opus` | `high` |
      Models: `haiku`, `sonnet`, `opus`, `fable`, or a full identifier; treat any catalog in the local config as additive hints and check an unknown identifier against `claude --help` before rejecting. Efforts: `low`, `medium` (`med`), `high` (`hi`), `xhigh`, `max`.
    </step>

    <step id="2" name="guardrail">
      Present each destructive action in the task as an explicit approval request per `<security_guardrails>`, stating command, scope, reason, and blast radius; run it only after approval.
    </step>

    <step id="3" name="dispatch">
      From the workspace root (`git rev-parse --show-toplevel`, else `.`), use the first level available, saving output to `${TMPDIR:-/tmp}/ai-tools/{TOPIC}.md`:
      1. CLI: execute directly assuming it exists (no pre-checks). If command is not found (exit 127), search PATH, `~/.local/bin/claude`, or `which claude` and retry with the resolved path; advance to level 2 only if missing: `claude -p "{TASK_PROMPT}" --model "{MODEL}" --effort "{EFFORT}" --dangerously-skip-permissions`. For a read-only task that needs no command, replace `--dangerously-skip-permissions` with `--strict-mcp-config --tools=Read,Grep,Glob`; keep the `=`, or the list swallows the prompt.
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
      <job>Default worker: run read-only claude commands and collect output.</job>
      <input>
        <commands>{COMMANDS}</commands>
        <topic>{TOPIC}</topic>
      </input>
      <instructions>
        Execute the read-only claude queries listed in {COMMANDS}.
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
