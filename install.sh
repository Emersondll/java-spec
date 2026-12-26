#!/usr/bin/env bash
# Installs the java-spec skill and its agent for Claude Code and Cursor.
#
#   ./install.sh                     for every project of this user (~/.claude)
#   ./install.sh --project <dir>     for one repository (<dir>/.claude)
#   ./install.sh --link              symlink instead of copy, so a git pull updates the install
#   ./install.sh --uninstall         remove it (combine with --project for one repository)
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENT="java-spec-engineer.md"
TARGET="$HOME"
LINK=false
REMOVE=false

fail() { echo "install.sh: $*" >&2; exit 1; }

while [ $# -gt 0 ]; do
  case "$1" in
    --project)
      [ $# -ge 2 ] || fail "--project needs a directory"
      [ -d "$2" ] || fail "not a directory: $2"
      TARGET="$(cd "$2" && pwd)"
      shift 2 ;;
    --link) LINK=true; shift ;;
    --uninstall) REMOVE=true; shift ;;
    -h|--help) sed -n '2,7p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) fail "unknown option: $1 (see --help)" ;;
  esac
done

[ "$TARGET" != "$SRC" ] || fail "the target is this repository"

SKILL_DIR="$TARGET/.claude/skills/java-spec"
AGENT_FILE="$TARGET/.claude/agents/$AGENT"

# Only replace or delete what this script could have created.
if [ -e "$SKILL_DIR" ] && ! grep -qs '^name: java-spec$' "$SKILL_DIR/SKILL.md"; then
  fail "$SKILL_DIR exists and is not java-spec. Nothing was changed."
fi
if [ -e "$AGENT_FILE" ] && ! grep -qs '^name: java-spec-engineer$' "$AGENT_FILE"; then
  fail "$AGENT_FILE exists and is not the java-spec agent. Nothing was changed."
fi

# A symlink is removed as a link. Its target is never touched.
rm -rf "$SKILL_DIR"
rm -f "$AGENT_FILE"

if $REMOVE; then
  echo "Removed java-spec from $TARGET/.claude"
  exit 0
fi

mkdir -p "$TARGET/.claude/skills" "$TARGET/.claude/agents"
if $LINK; then
  ln -s "$SRC" "$SKILL_DIR"
  ln -s "$SRC/agents/$AGENT" "$AGENT_FILE"
else
  mkdir "$SKILL_DIR"
  cp -R "$SRC/SKILL.md" "$SRC/README.md" "$SRC/LICENSE" "$SRC/references" "$SRC/scripts" "$SKILL_DIR/"
  rm -rf "$SKILL_DIR/scripts/__pycache__"
  cp "$SRC/agents/$AGENT" "$AGENT_FILE"
fi

echo "Skill: $SKILL_DIR"
echo "Agent: $AGENT_FILE"
echo "Start a new session in Claude Code or Cursor to load them."
