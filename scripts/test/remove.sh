# shellcheck shell=bash
# remove.sh — proves README rules 13-15, 17, 20 against scripts/shell/remove.sh:
# remove only what ai-tools created, keep locally modified copies unless
# --force, never touch a symlink pointing elsewhere, gate --instructions,
# --force, and --purge, sweep stale links without crossing outside $AI_TOOLS,
# and never touch $HOME/.ai-tools/USER-AGENTS.md.
#
# Every case installs first (via t_run on install.sh) unless noted otherwise,
# so removal has something real to act on.
#
# Note on exit codes: SKIP (rule 15's "skip and report") does not itself
# raise the exit code — only WARN does (scripts/shell/lib.sh: finish() exits
# 2 only when $WARN > 0; see README rule 20, "2 finished with warnings").
# Several cases below observed exit 0 where an earlier draft of this file
# (mirroring the base plan's prose) expected exit 2 for a skip-only run; the
# assertions here follow the observed, README-consistent behaviour and this
# is recorded in the stage's Implementation log rather than treated as a
# scripts/shell defect.
#
case_remove_removes_installed_copies() {
  local root
  t_fixture
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code
  t_assert_exit 0
  t_assert_line "removed link:"
  t_assert_absent "$root/home/.claude/skills/gc-ai-tools"
  if [ -e "$root/home/.claude/CLAUDE.md" ] || [ -L "$root/home/.claude/CLAUDE.md" ]; then
    ok "$T_CASE: instructions still present (no --instructions): $root/home/.claude/CLAUDE.md"
  else
    warn "$T_CASE: instructions unexpectedly absent: $root/home/.claude/CLAUDE.md"
  fi

  t_cleanup "$root"
}

case_remove_removes_installed_fallback_copies() {
  local root
  t_fixture
  root="$T_ROOT"

  t_run_no_symlink "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code
  t_assert_exit 0
  t_assert_line "removed copy:"
  t_assert_absent "$root/home/.claude/skills/gc-ai-tools"

  t_cleanup "$root"
}

case_remove_idempotent() {
  local root
  t_fixture
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code
  t_assert_exit 0
  t_assert_line "ok: absent:"
  t_assert_no_line "WARN:"

  t_cleanup "$root"
}

case_remove_modified_copy_kept() {
  local root
  t_fixture --modified-copy
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code
  t_assert_exit 0
  t_assert_line "SKIP: copy was modified locally, user work preserved: $T_MODIFIED_COPY_PATH"
  t_assert_regular_directory "$T_MODIFIED_COPY_PATH"
  if grep -qF 'local edit that matches no revision' "$T_MODIFIED_COPY_PATH/SKILL.md"; then
    ok "$T_CASE: modified copy survived byte-for-byte: $T_MODIFIED_COPY_PATH"
  else
    warn "$T_CASE: modified copy lost its local edit: $T_MODIFIED_COPY_PATH"
  fi
  # Every unmodified copy from the same installation must be gone.
  t_assert_absent "$root/home/.claude/skills/gc-ai-tools"

  t_cleanup "$root"
}

case_remove_foreign_file_kept() {
  local root
  t_fixture --foreign-skill
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code
  t_assert_exit 0
  # This foreign directory occupies a skill's destination, so
  # safe_uninstall_copy compares content and finds it does not match the
  # ai-tools source, producing a "modified locally" skip.
  t_assert_line "SKIP: copy was modified locally, user work preserved: $T_FOREIGN_SKILL_PATH"
  t_assert_regular_directory "$T_FOREIGN_SKILL_PATH"
  t_assert_content "$T_FOREIGN_SKILL_PATH/SKILL.md" "not an ai-tools file"

  t_cleanup "$root"
}

case_remove_force_removes_modified_copy() {
  local root
  t_fixture --modified-copy
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --force
  t_assert_exit 0
  t_assert_line "force-removed copy: $T_MODIFIED_COPY_PATH"
  t_assert_absent "$T_MODIFIED_COPY_PATH"
  t_assert_absent "$root/home/.claude/skills/gc-ai-tools"

  t_cleanup "$root"
}

case_remove_force_removes_foreign_destination() {
  local root
  t_fixture --foreign-skill
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --force
  t_assert_exit 0
  t_assert_line "force-removed copy: $T_FOREIGN_SKILL_PATH"
  t_assert_absent "$T_FOREIGN_SKILL_PATH"

  t_cleanup "$root"
}

case_remove_force_keeps_external_symlink() {
  local root before_target
  t_fixture --external-symlink
  root="$T_ROOT"
  before_target=$(readlink "$T_EXTERNAL_SYMLINK_PATH")

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --force
  t_assert_exit 0
  t_assert_line "SKIP: symlink not to ai-tools: $T_EXTERNAL_SYMLINK_PATH -> $before_target"
  t_assert_symlink "$T_EXTERNAL_SYMLINK_PATH" "$root"
  t_assert_regular_file "$root/external-skill/SKILL.md"
  t_assert_content "$root/external-skill/SKILL.md" "outside ai-tools"

  t_cleanup "$root"
}

case_remove_force_instructions() {
  local root
  t_fixture --foreign-instructions
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --instructions
  t_assert_regular_file "$T_FOREIGN_INSTRUCTIONS_PATH"
  t_assert_content "$T_FOREIGN_INSTRUCTIONS_PATH" "not an ai-tools file"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --instructions --force
  t_assert_exit 0
  t_assert_line "force-removed copy: $T_FOREIGN_INSTRUCTIONS_PATH"
  t_assert_absent "$T_FOREIGN_INSTRUCTIONS_PATH"

  t_cleanup "$root"
}

case_remove_force_dry_run() {
  local root snap
  t_fixture --modified-copy
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  snap=$(t_snapshot "$root/home")

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --force --dry-run
  t_assert_exit 0
  t_assert_line "ok: would force-remove copy: $T_MODIFIED_COPY_PATH"
  t_assert_unchanged "$root/home" "$snap"
  t_assert_regular_directory "$T_MODIFIED_COPY_PATH"
  if grep -qF 'local edit that matches no revision' "$T_MODIFIED_COPY_PATH/SKILL.md"; then
    ok "$T_CASE: --force --dry-run left the local edit: $T_MODIFIED_COPY_PATH"
  else
    warn "$T_CASE: --force --dry-run lost the local edit: $T_MODIFIED_COPY_PATH"
  fi

  rm -f "$snap"
  t_cleanup "$root"
}

case_remove_external_symlink_kept() {
  # A foreign target remains foreign even when its parent path contains the
  # text "ai-tools" (the fixture root itself does).
  local root before_target
  t_fixture --external-symlink
  root="$T_ROOT"
  before_target=$(readlink "$T_EXTERNAL_SYMLINK_PATH")

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code
  t_assert_exit 0
  t_assert_line "SKIP: symlink not to ai-tools: $T_EXTERNAL_SYMLINK_PATH -> $before_target"
  t_assert_symlink "$T_EXTERNAL_SYMLINK_PATH" "$root"

  t_cleanup "$root"
}

case_remove_agents_md_untouched() {
  local root ref
  t_fixture
  root="$T_ROOT"
  ref=$(mktemp "${TMPDIR:-/tmp}/t-remove-agentsmd-ref.XXXXXX") || fatal "$T_CASE: mktemp failed"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  printf 'my custom overlay\nline two\n' > "$root/home/.ai-tools/USER-AGENTS.md"
  cp "$root/home/.ai-tools/USER-AGENTS.md" "$ref"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code
  if cmp -s "$ref" "$root/home/.ai-tools/USER-AGENTS.md"; then ok "$T_CASE: USER-AGENTS.md unchanged after remove.sh"
  else warn "$T_CASE: USER-AGENTS.md changed after remove.sh"; fi

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --instructions --force
  if cmp -s "$ref" "$root/home/.ai-tools/USER-AGENTS.md"; then ok "$T_CASE: USER-AGENTS.md unchanged after remove.sh --instructions --force"
  else warn "$T_CASE: USER-AGENTS.md changed after remove.sh --instructions --force"; fi

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --force --purge --yes
  if cmp -s "$ref" "$root/home/.ai-tools/USER-AGENTS.md"; then ok "$T_CASE: USER-AGENTS.md unchanged after remove.sh --force --purge --yes"
  else warn "$T_CASE: USER-AGENTS.md changed after remove.sh --force --purge --yes"; fi

  rm -f "$ref"
  t_cleanup "$root"
}

case_remove_instructions_gate() {
  local root
  t_fixture
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code
  t_assert_symlink "$root/home/.claude/CLAUDE.md" "$root/home/.ai-tools"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --instructions
  t_assert_absent "$root/home/.claude/CLAUDE.md"

  t_cleanup "$root"
}

case_remove_codex_instructions() {
  # Removal drops AGENTS.md and never the user-authored AGENTS.override.md.
  local root
  t_fixture
  root="$T_ROOT"

  printf 'my override\n' > "$root/home/.codex/AGENTS.override.md"
  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses codex
  t_assert_exit 0
  t_assert_symlink "$root/home/.codex/AGENTS.md" "$root/home/.ai-tools"
  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses codex --instructions --force
  t_assert_exit 0
  t_assert_absent "$root/home/.codex/AGENTS.md"
  t_assert_content "$root/home/.codex/AGENTS.override.md" "my override"

  t_cleanup "$root"
}

case_remove_antigravity_instructions() {
  local root
  t_fixture
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses antigravity

  t_assert_symlink "$root/home/.gemini/GEMINI.md" "$root/home/.ai-tools"
  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses antigravity --instructions
  t_assert_absent "$root/home/.gemini/GEMINI.md"

  t_cleanup "$root"
}

case_remove_copilot_instructions() {
  local root dest
  t_fixture
  root="$T_ROOT"
  dest="$root/home/.copilot/instructions/ai-tools.instructions.md"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses copilot
  t_assert_symlink "$dest" "$root/home/.ai-tools"
  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses copilot --instructions
  t_assert_absent "$dest"

  t_cleanup "$root"
}

case_remove_stale_link_sweep() {
  local root real_dir
  t_fixture --stale-link
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code

  # A real directory whose name contains ai-tools must survive the sweep.
  real_dir="$root/home/.claude/skills/some-real-ai-tools-dir"
  mkdir -p "$real_dir" || fatal "$T_CASE: cannot create $real_dir"
  printf 'not a link\n' > "$real_dir/f"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code
  t_assert_exit 0
  t_assert_line "removed link: $T_STALE_LINK_PATH"
  t_assert_absent "$T_STALE_LINK_PATH"
  if [ -d "$real_dir" ] && [ ! -L "$real_dir" ]; then
    ok "$T_CASE: real directory survived the sweep: $real_dir"
  else
    warn "$T_CASE: real directory did not survive the sweep: $real_dir"
  fi

  t_cleanup "$root"

  t_fixture --stale-link
  root="$T_ROOT"
  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --no-sweep
  t_assert_symlink "$T_STALE_LINK_PATH" "$root/home/.ai-tools"

  t_cleanup "$root"
}

case_remove_purge_refuses_without_confirmation() {
  local root
  t_fixture
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  printf 'keep me\n' > "$root/home/.ai-tools/USER-AGENTS.md"

  t_run_stdin "$root" "no" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --purge
  t_assert_exit 0
  t_assert_line "SKIP: purge not confirmed:"
  if [ -d "$root/home/.ai-tools" ]; then ok "$T_CASE: clone survived a refused purge"
  else warn "$T_CASE: clone deleted despite refused purge"; fi

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --purge --yes
  t_assert_exit 0
  t_assert_line "ok: deleted: $root/home/.ai-tools"
  if [ ! -d "$root/home/.ai-tools/.git" ]; then ok "$T_CASE: clone deleted by --purge --yes"
  else warn "$T_CASE: clone survived --purge --yes"; fi
  t_assert_regular_file "$root/home/.ai-tools/USER-AGENTS.md"
  t_assert_content "$root/home/.ai-tools/USER-AGENTS.md" "keep me"

  t_cleanup "$root"

  t_fixture
  root="$T_ROOT"
  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --purge --dry-run
  t_assert_exit 0
  t_assert_line "ok: would delete: $root/home/.ai-tools"
  if [ -d "$root/home/.ai-tools" ]; then ok "$T_CASE: --purge --dry-run left the clone in place"
  else warn "$T_CASE: --purge --dry-run deleted the clone"; fi

  t_cleanup "$root"
}

case_remove_dry_run_changes_nothing() {
  local root snap
  t_fixture
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  snap=$(t_snapshot "$root/home")

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --dry-run
  t_assert_exit 0
  t_assert_unchanged "$root/home" "$snap"

  rm -f "$snap"
  t_cleanup "$root"
}

case_remove_without_a_clone() {
  local root saved
  t_fixture
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code

  saved="$root/saved-scripts"
  cp -r "$root/home/.ai-tools/scripts" "$saved" || fatal "$T_CASE: cannot save scripts before deleting the clone"
  rm -rf "$root/home/.ai-tools"

  t_run "$root" "$saved/shell/remove.sh" --harnesses claude-code
  t_assert_exit 2
  t_assert_line "WARN: $root/home/.ai-tools missing — copies cannot be verified; removing links only (sweep)"
  t_assert_absent "$root/home/.claude/skills/gc-ai-tools"

  t_cleanup "$root"
}

case_remove_fallback_copies_without_a_clone() {
  local root saved
  t_fixture
  root="$T_ROOT"

  t_run_no_symlink "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code

  saved="$root/saved-scripts"
  cp -r "$root/home/.ai-tools/scripts" "$saved" || fatal "$T_CASE: cannot save scripts before deleting the clone"
  rm -rf "$root/home/.ai-tools"

  t_run "$root" "$saved/shell/remove.sh" --harnesses claude-code
  t_assert_exit 2
  t_assert_line "WARN: $root/home/.ai-tools missing — copies cannot be verified; removing links only (sweep)"
  t_assert_regular_directory "$root/home/.claude/skills/gc-ai-tools"

  t_cleanup "$root"
}

case_remove_all_harnesses() {
  local root home
  t_fixture
  root="$T_ROOT"
  home="$root/home"

  t_run "$root" "$home/.ai-tools/scripts/shell/install.sh" --harnesses all
  t_run "$root" "$home/.ai-tools/scripts/shell/remove.sh" --harnesses all
  t_assert_exit 0
  t_assert_absent "$home/.claude/skills/gc-ai-tools"
  t_assert_absent "$home/.codex/skills/gc-ai-tools"
  t_assert_absent "$home/.copilot/skills/gc-ai-tools"
  t_assert_absent "$home/.gemini/config/skills/gc-ai-tools"

  t_cleanup "$root"
}

case_remove_precondition_failures() {
  local root
  t_fixture
  root="$T_ROOT"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses bogus
  t_assert_exit 1

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses
  t_assert_exit 1

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --nope-this-flag
  t_assert_exit 1

  t_cleanup "$root"
}

case_remove_preserves_orphan_without_force() {
  local root home orphan_skill

  t_fixture
  root="$T_ROOT"
  home="$root/home"
  orphan_skill="$home/.claude/skills/retired-ai-tools"

  mkdir -p "$orphan_skill"
  printf 'name: retired-ai-tools\n' > "$orphan_skill/SKILL.md"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code
  t_assert_exit 0
  t_assert_line "SKIP: orphan ai-tools skill (use --overwrite or --force to remove): $orphan_skill"
  t_assert_regular_file "$orphan_skill/SKILL.md"

  t_cleanup "$root"
}

case_remove_prunes_orphan_with_force() {
  local root home orphan_skill

  t_fixture
  root="$T_ROOT"
  home="$root/home"
  orphan_skill="$home/.claude/skills/retired-ai-tools"

  mkdir -p "$orphan_skill"
  printf 'name: retired-ai-tools\n' > "$orphan_skill/SKILL.md"

  t_run "$root" "$root/home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --force
  t_assert_exit 0
  t_assert_line "ok: force-removed orphan skill: $orphan_skill"
  t_assert_absent "$orphan_skill"

  t_cleanup "$root"
}

case_remove_parent_symlink_protects_agents_md() {
  local root home
  t_fixture
  root="$T_ROOT"
  home="$root/home"

  printf 'user overrides\n' > "$home/.ai-tools/USER-AGENTS.md"
  rm -rf "$home/.claude"
  mkdir -p "$home/.claude/skills" || fatal "$T_CASE: cannot create skills root"
  ln -s "$home/.ai-tools/USER-AGENTS.md" "$home/.claude/CLAUDE.md" || fatal "$T_CASE: cannot alias CLAUDE.md to USER-AGENTS.md"

  t_run "$root" "$home/.ai-tools/scripts/shell/remove.sh" \
    --harnesses claude-code --instructions --force
  t_assert_exit 2
  t_assert_line "refusing \$HOME/.ai-tools/USER-AGENTS.md alias:"
  t_assert_content "$home/.ai-tools/USER-AGENTS.md" "user overrides"

  t_cleanup "$root"
}

case_remove_home_with_spaces_sweeps_stale_link() {
  local root home stale
  t_fixture
  root="$T_ROOT"
  mv "$root/home" "$root/home with spaces" || fatal "$T_CASE: cannot rename HOME"
  home="$root/home with spaces"
  stale="$home/.claude/skills/old-layout-ai-tools"
  ln -s "$home/.ai-tools/skills/gc-ai-tools" "$stale" \
    || fatal "$T_CASE: cannot create stale link under spaced HOME"

  t_run_at "$root" "$home" "$home/.ai-tools" \
    "$home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code
  t_assert_exit 0
  t_assert_line "removed link: $stale"
  t_assert_absent "$stale"

  t_cleanup "$root"
}

case_remove_failed_rm_is_warning() {
  local root home wrapper real_rm skill
  t_fixture
  root="$T_ROOT"
  home="$root/home"
  skill="$home/.claude/skills/gc-ai-tools"

  t_run "$root" "$home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_assert_symlink "$skill" "$root/home/.ai-tools"

  wrapper="$root/bin"
  mkdir -p "$wrapper" || fatal "$T_CASE: cannot create wrapper dir"
  real_rm=$(command -v rm)
  cat > "$wrapper/rm" <<EOF
#!/bin/sh
for a in "\$@"; do
  case "\$a" in
    *skills/*-ai-tools*) exit 1 ;;
  esac
done
exec $real_rm "\$@"
EOF
  chmod +x "$wrapper/rm" || fatal "$T_CASE: cannot chmod rm wrapper"

  PATH="$wrapper:$PATH" t_run "$root" "$home/.ai-tools/scripts/shell/remove.sh" \
    --harnesses claude-code
  t_assert_exit 2
  t_assert_line "cannot remove link:"
  t_assert_line "still linked: $skill"
  t_assert_symlink "$skill" "$root/home/.ai-tools"

  t_cleanup "$root"
}

case_remove_purge_rejects_foreign_ai_tools() {
  local root home foreign
  t_fixture
  root="$T_ROOT"
  home="$root/home"
  foreign="$root/unrelated"
  mkdir -p "$foreign" || fatal "$T_CASE: cannot create foreign AI_TOOLS"
  printf 'keep\n' > "$foreign/keep.txt"

  t_run_at "$root" "$home" "$foreign" \
    "$home/.ai-tools/scripts/shell/remove.sh" --harnesses copilot --purge --yes
  t_assert_exit 1
  t_assert_line "AI_TOOLS must be"
  t_assert_regular_file "$foreign/keep.txt"
  t_assert_content "$foreign/keep.txt" "keep"

  t_cleanup "$root"
}

case_remove_preserves_user_agents_model_tiers() {
  local root home agents_md ref
  t_fixture
  root="$T_ROOT"
  home="$root/home"
  agents_md="$home/.ai-tools/USER-AGENTS.md"
  ref="$root/user-agents.ref"

  cat > "$agents_md" <<'EOF'
# User-owned agent instructions

<user_custom_instructions>
  <planning>
    <rule id="custom">Keep this verbatim.</rule>
  </planning>
</user_custom_instructions>

<model_tiers updated="2026-12-25">
  Overrides apply per field.

  | Harness | Tier | Model | Effort |
  |---|---|---|---|
  | `agy` | `junior` | `gemini-helium` | `low` |
</model_tiers>
EOF
  cp "$agents_md" "$ref" || fatal "$T_CASE: cannot snapshot USER-AGENTS.md"

  t_run "$root" "$home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_assert_exit 0
  if cmp -s "$ref" "$agents_md"; then ok "$T_CASE: USER-AGENTS.md byte-identical after install.sh"
  else warn "$T_CASE: USER-AGENTS.md changed after install.sh"; fi

  t_run "$root" "$home/.ai-tools/scripts/shell/update.sh" --harnesses claude-code
  t_assert_exit 0
  if cmp -s "$ref" "$agents_md"; then ok "$T_CASE: USER-AGENTS.md byte-identical after update.sh"
  else warn "$T_CASE: USER-AGENTS.md changed after update.sh"; fi

  t_run "$root" "$home/.ai-tools/scripts/shell/remove.sh" --harnesses claude-code --force --purge --yes
  t_assert_exit 0
  if cmp -s "$ref" "$agents_md"; then ok "$T_CASE: USER-AGENTS.md byte-identical after remove.sh --force --purge --yes"
  else warn "$T_CASE: USER-AGENTS.md changed after remove.sh --force --purge --yes"; fi

  t_cleanup "$root"
}

