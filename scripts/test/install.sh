# shellcheck shell=bash
# install.sh case file — README rules 12-17, 20 against scripts/shell/install.sh.
# Each case builds its own fixture via t_fixture and passes an explicit
# --harnesses list so assertions can name exact destination paths.

t_install() {
  # usage: t_install <root> [args...] -- runs install.sh under test
  local root="$1"
  shift
  t_run "$root" "$root/home/.ai-tools/scripts/shell/install.sh" "$@"
}

case_install_fresh() {
  # Rule 12: fresh install symlinks every skill and instructions.
  local root f base
  t_fixture
  root="$T_ROOT"

  t_install "$root" --harnesses claude-code
  t_assert_exit 0

  for f in "$root/home/.ai-tools/skills"/*-ai-tools; do
    [ -d "$f" ] || continue
    base=$(basename "$f")
    t_assert_symlink "$root/home/.claude/skills/$base" "$root/home/.ai-tools"
  done

  t_assert_symlink "$root/home/.claude/CLAUDE.md" "$root/home/.ai-tools"
  t_assert_line "linked:"
  t_assert_no_line "WARN:"

  t_cleanup "$root"
}

case_install_idempotent() {
  # Rule 15: running install.sh twice changes nothing on the second run.
  local root before
  t_fixture
  root="$T_ROOT"

  t_install "$root" --harnesses claude-code
  t_assert_exit 0

  before=$(t_snapshot "$root/home/.claude")
  t_install "$root" --harnesses claude-code
  t_assert_exit 0
  t_assert_line "already linked:"
  t_assert_no_line "SKIP:"
  t_assert_no_line "WARN:"
  t_assert_unchanged "$root/home/.claude" "$before"
  rm -f "$before"

  t_cleanup "$root"
}

case_install_foreign_file_skipped() {
  # Rules 13, 15, 20: a foreign directory on a destination is skipped, not
  # overwritten, and the run still finishes the rest of the skills.
  local root
  t_fixture --foreign-skill
  root="$T_ROOT"

  t_install "$root" --harnesses claude-code
  t_assert_exit 2
  t_assert_line "SKIP: exists, not overwriting: $T_FOREIGN_SKILL_PATH"
  t_assert_content "$T_FOREIGN_SKILL_PATH/SKILL.md" "not an ai-tools file"
  t_assert_symlink "$root/home/.claude/skills/gh-ai-tools" "$root/home/.ai-tools"

  t_cleanup "$root"
}

case_install_symlink_elsewhere_skipped() {
  # A symlink pointing outside ai-tools is skipped, not replaced.
  local root before_target
  t_fixture --external-symlink
  root="$T_ROOT"
  before_target=$(readlink "$T_EXTERNAL_SYMLINK_PATH")

  t_install "$root" --harnesses claude-code
  t_assert_exit 2
  if [ "$(readlink "$T_EXTERNAL_SYMLINK_PATH")" = "$before_target" ]; then
    ok "$T_CASE: symlink target unchanged: $T_EXTERNAL_SYMLINK_PATH"
  else
    warn "$T_CASE: symlink target changed: $T_EXTERNAL_SYMLINK_PATH"
  fi

  t_cleanup "$root"
}

case_install_overwrite_conflicts() {
  # Rule 13: --overwrite replaces only selected-harness artifact conflicts.
  local root external_target
  t_fixture --foreign-skill --foreign-instructions
  root="$T_ROOT"

  external_target="$root/external-skill"
  mkdir -p "$external_target" || fatal "$T_CASE: cannot create $external_target"
  printf 'external target stays intact\n' > "$external_target/SKILL.md"
  rm -rf "$root/home/.claude/skills/az-ai-tools"
  ln -s "$external_target" "$root/home/.claude/skills/az-ai-tools" \
    || fatal "$T_CASE: cannot stage foreign symlink"

  t_install "$root" --harnesses claude-code --overwrite
  t_assert_exit 0
  t_assert_symlink "$T_FOREIGN_SKILL_PATH" "$root/home/.ai-tools"
  t_assert_symlink "$root/home/.claude/skills/az-ai-tools" "$root/home/.ai-tools"
  t_assert_symlink "$T_FOREIGN_INSTRUCTIONS_PATH" "$root/home/.ai-tools"
  t_assert_content "$external_target/SKILL.md" "external target stays intact"

  t_cleanup "$root"
}

case_install_agents_md_absent() {
  # Rule 17: $HOME/.ai-tools/USER-AGENTS.md is not an install artifact — absent stays absent.
  local root
  t_fixture
  root="$T_ROOT"

  t_install "$root" --harnesses claude-code
  t_assert_exit 0
  t_assert_absent "$root/home/.ai-tools/USER-AGENTS.md"

  t_cleanup "$root"
}

case_install_agents_md_present() {
  # Rule 17: $HOME/.ai-tools/USER-AGENTS.md is user-owned and never touched when present.
  local root
  t_fixture
  root="$T_ROOT"
  printf 'user overrides\n' > "$root/home/.ai-tools/USER-AGENTS.md"

  t_install "$root" --harnesses claude-code
  t_assert_exit 0
  t_assert_content "$root/home/.ai-tools/USER-AGENTS.md" "user overrides"
  if [ -L "$root/home/.ai-tools/USER-AGENTS.md" ]; then
    warn "$T_CASE: USER-AGENTS.md became a symlink: $root/home/.ai-tools/USER-AGENTS.md"
  else
    ok "$T_CASE: USER-AGENTS.md is not a symlink: $root/home/.ai-tools/USER-AGENTS.md"
  fi

  t_cleanup "$root"
}

case_install_dry_run() {
  # Rule 20: --dry-run reports without changing anything.
  local root before
  t_fixture
  root="$T_ROOT"

  before=$(t_snapshot "$root/home")
  t_install "$root" --harnesses claude-code --dry-run
  t_assert_exit 0
  t_assert_line "would link:"
  t_assert_line "(dry-run: nothing was changed)"
  t_assert_line "info: dry-run: verification skipped"
  t_assert_unchanged "$root/home" "$before"
  rm -f "$before"

  t_cleanup "$root"
}

case_install_copies_migrated_to_symlinks() {
  # Rule 12: unmodified copies migrate to symlinks without --overwrite.
  local root source_skill
  t_fixture
  root="$T_ROOT"

  source_skill="$root/home/.ai-tools/skills/gc-ai-tools"
  mkdir -p "$root/home/.claude/skills/gc-ai-tools"
  cp -R "$source_skill"/* "$root/home/.claude/skills/gc-ai-tools/"
  cp "$root/home/.ai-tools/AI-TOOLS-AGENTS.md" "$root/home/.claude/CLAUDE.md"

  t_install "$root" --harnesses claude-code
  t_assert_exit 0
  t_assert_symlink "$root/home/.claude/skills/gc-ai-tools" "$root/home/.ai-tools"
  t_assert_symlink "$root/home/.claude/CLAUDE.md" "$root/home/.ai-tools"

  t_cleanup "$root"
}

case_install_no_symlink_fallback() {
  # Rule 12: copy fallback when the OS/fs refuses symlinks.
  local root f base
  t_fixture
  root="$T_ROOT"

  t_run_no_symlink "$root" "$root/home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_assert_exit 0
  t_assert_line "ok: copied (will not track updates):"

  for f in "$root/home/.ai-tools/skills"/*-ai-tools; do
    [ -d "$f" ] || continue
    base=$(basename "$f")
    t_assert_regular_directory "$root/home/.claude/skills/$base"
    t_assert_same_content "$root/home/.claude/skills/$base" "$f"
  done

  t_assert_regular_file "$root/home/.claude/CLAUDE.md"
  t_assert_same_content "$root/home/.claude/CLAUDE.md" "$root/home/.ai-tools/AI-TOOLS-AGENTS.md"

  t_cleanup "$root"
}

case_install_codex_instructions() {
  # Codex uses AGENTS.md; an existing AGENTS.override.md is reported, never touched.
  local root
  t_fixture
  root="$T_ROOT"

  t_install "$root" --harnesses codex
  t_assert_exit 0
  t_assert_symlink "$root/home/.codex/AGENTS.md" "$root/home/.ai-tools"
  t_assert_symlink "$root/home/.codex/skills/gc-ai-tools" "$root/home/.ai-tools"
  t_assert_no_line "AGENTS.override.md"

  printf 'my override\n' > "$root/home/.codex/AGENTS.override.md"
  t_install "$root" --harnesses codex
  t_assert_exit 0
  t_assert_line "AGENTS.override.md exists and takes precedence"
  t_assert_content "$root/home/.codex/AGENTS.override.md" "my override"

  t_cleanup "$root"
}

case_install_antigravity_instructions() {
  # Antigravity uses GEMINI.md plus config/skills/. Do not install into the
  # retired Gemini CLI skills root ~/.gemini/skills.
  local root
  t_fixture
  root="$T_ROOT"

  t_install "$root" --harnesses antigravity
  t_assert_exit 0
  t_assert_symlink "$root/home/.gemini/GEMINI.md" "$root/home/.ai-tools"
  t_assert_symlink "$root/home/.gemini/config/skills/gc-ai-tools" "$root/home/.ai-tools"
  t_assert_symlink "$root/home/.gemini/config/skills/az-ai-tools" "$root/home/.ai-tools"
  t_assert_absent "$root/home/.gemini/skills/gc-ai-tools"

  t_cleanup "$root"
}

case_install_no_instructions() {
  # --no-instructions skips the instructions destination and its verification.
  local root
  t_fixture
  root="$T_ROOT"

  t_install "$root" --harnesses claude-code --no-instructions
  t_assert_exit 0
  t_assert_absent "$root/home/.claude/CLAUDE.md"
  t_assert_no_line "WARN:"

  t_cleanup "$root"
}

case_install_all_includes_undetected_harnesses() {
  # Explicit all selects every supported harness, even when none is detected.
  local root home
  t_fixture
  root="$T_ROOT"
  home="$root/home"
  rm -rf "$home/.claude" "$home/.codex" "$home/.copilot" "$home/.gemini"

  t_install "$root" --harnesses all
  t_assert_exit 0
  t_assert_symlink "$home/.claude/skills/gc-ai-tools" "$home/.ai-tools"
  t_assert_symlink "$home/.codex/skills/gc-ai-tools" "$home/.ai-tools"
  t_assert_symlink "$home/.codex/AGENTS.md" "$home/.ai-tools"
  t_assert_symlink "$home/.copilot/skills/gc-ai-tools" "$home/.ai-tools"
  t_assert_symlink "$home/.gemini/config/skills/gc-ai-tools" "$home/.ai-tools"
  t_assert_symlink "$home/.copilot/instructions/ai-tools.instructions.md" "$home/.ai-tools"

  t_cleanup "$root"
}

case_install_copilot_instructions_frontmatter() {
  # Copilot user instructions attach automatically only with applyTo.
  local root dest
  t_fixture
  root="$T_ROOT"

  t_install "$root" --harnesses copilot
  t_assert_exit 0
  dest="$root/home/.copilot/instructions/ai-tools.instructions.md"
  t_assert_symlink "$dest" "$root/home/.ai-tools"
  t_assert_content "$dest" 'applyTo: "**"'
  t_assert_no_line "no global instructions destination: copilot"

  t_cleanup "$root"
}

case_install_bogus_harness() {
  local root
  t_fixture
  root="$T_ROOT"

  t_install "$root" --harnesses bogus
  t_assert_exit 1
  t_assert_line "ERROR: unknown harness"

  t_cleanup "$root"
}

case_install_harnesses_missing_value() {
  local root
  t_fixture
  root="$T_ROOT"

  t_install "$root" --harnesses
  t_assert_exit 1

  t_cleanup "$root"
}

case_install_bogus_flag() {
  local root
  t_fixture
  root="$T_ROOT"

  t_install "$root" --bogus
  t_assert_exit 1
  t_assert_line "usage: install.sh"

  t_cleanup "$root"
}

case_install_not_a_clone() {
  local root
  t_fixture
  root="$T_ROOT"
  rm -rf "$root/home/.ai-tools"
  mkdir -p "$root/home/.ai-tools" || fatal "$T_CASE: cannot create non-clone dir"

  # The sandbox's own install.sh no longer exists (it lived under the clone
  # just wiped above), so run this suite's own install.sh instead; t_run
  # still points AI_TOOLS at the sandboxed (non-clone) path, which is what
  # ensure_clone must reject.
  t_run "$root" "$AI_TOOLS/scripts/shell/install.sh" --harnesses claude-code
  t_assert_exit 1
  t_assert_line "is not an ai-tools clone"

  t_cleanup "$root"
}

case_bootstrap_already_cloned() {
  local root home
  t_fixture
  root="$T_ROOT"
  home="$root/home"

  t_run "$root" "$AI_TOOLS/scripts/shell/install-bash.sh"
  t_assert_exit 0
  t_assert_line "ai-tools is already cloned at"
  t_assert_line "scripts/shell/update.sh"

  t_cleanup "$root"
}

case_bootstrap_clones_then_installs() {
  local root home
  t_fixture
  root="$T_ROOT"
  home="$root/home"
  rm -rf "$home/.ai-tools"

  t_run "$root" "$AI_TOOLS/scripts/shell/install-bash.sh" --harnesses claude-code
  t_assert_exit 0
  t_assert_regular_file "$home/.ai-tools/scripts/shell/install.sh"
  t_assert_symlink "$home/.claude/skills/gc-ai-tools" "$home/.ai-tools"

  t_cleanup "$root"
}

case_bootstrap_rejects_non_clone() {
  local root
  t_fixture
  root="$T_ROOT"
  rm -rf "$root/home/.ai-tools"
  mkdir -p "$root/home/.ai-tools" || fatal "$T_CASE: cannot create non-clone dir"

  t_run "$root" "$AI_TOOLS/scripts/shell/install-bash.sh"
  t_assert_exit 1
  t_assert_line "exists but is not an ai-tools clone"

  t_cleanup "$root"
}

case_install_parent_symlink_protects_agents_md() {
  # Rule 17: a harness destination that aliases $HOME/.ai-tools/USER-AGENTS.md must not let --overwrite
  # replace $HOME/.ai-tools/USER-AGENTS.md (resolved destination, including parent symlinks).
  local root home
  t_fixture
  root="$T_ROOT"
  home="$root/home"

  printf 'user overrides\n' > "$home/.ai-tools/USER-AGENTS.md"
  rm -rf "$home/.claude"
  mkdir -p "$home/.claude"
  ln -s "$home/.ai-tools/USER-AGENTS.md" "$home/.claude/CLAUDE.md" || fatal "$T_CASE: cannot alias CLAUDE.md to USER-AGENTS.md"

  t_install "$root" --harnesses claude-code --overwrite
  t_assert_exit 2
  t_assert_line "refusing \$HOME/.ai-tools/USER-AGENTS.md alias:"
  t_assert_content "$home/.ai-tools/USER-AGENTS.md" "user overrides"
  t_assert_symlink "$home/.claude/skills/gc-ai-tools" "$home/.ai-tools"

  t_cleanup "$root"
}

case_install_home_with_spaces() {
  local root home
  t_fixture
  root="$T_ROOT"
  mv "$root/home" "$root/home with spaces" || fatal "$T_CASE: cannot rename HOME"
  home="$root/home with spaces"

  t_run_at "$root" "$home" "$home/.ai-tools" \
    "$home/.ai-tools/scripts/shell/install.sh" --harnesses claude-code
  t_assert_exit 0
  t_assert_symlink "$home/.claude/skills/gc-ai-tools" "$home/.ai-tools"
  t_assert_symlink "$home/.claude/CLAUDE.md" "$home/.ai-tools"

  t_cleanup "$root"
}
