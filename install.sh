#!/usr/bin/env bash
# Installs java-spec (skill + agent) and optionally Athena (18-agent team).
#
#   ./install.sh                         java-spec for all projects (~/.claude)
#   ./install.sh --athena                java-spec + Athena for all projects (~/.claude)
#   ./install.sh --project <dir>         for one repository (<dir>/.claude)
#   ./install.sh --dir .agents           use .agents instead of .claude
#   ./install.sh --link                  symlink instead of copy (git pull updates it)
#   ./install.sh --uninstall             remove java-spec (with --athena, removes only Athena)
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENT="java-spec-engineer.md"
ATHENA="$SRC/athena"
TARGET="$HOME"
DIR=".claude"
WITH_ATHENA=false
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
    --dir)
      [ $# -ge 2 ] || fail "--dir needs .claude or .agents"
      DIR="$2"
      shift 2 ;;
    --athena) WITH_ATHENA=true; shift ;;
    --link) LINK=true; shift ;;
    --uninstall) REMOVE=true; shift ;;
    -h|--help) sed -n '2,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) fail "unknown option: $1 (see --help)" ;;
  esac
done

[ "$TARGET" != "$SRC" ] || fail "the target is this repository"
case "$DIR" in .claude|.agents) ;; *) fail "--dir must be .claude or .agents" ;; esac

BASE="$TARGET/$DIR"
SKILL_DIR="$BASE/skills/java-spec"
AGENT_FILE="$BASE/agents/$AGENT"

# Check every destination before changing anything.
if ! $REMOVE || ! $WITH_ATHENA; then
  if [ -e "$SKILL_DIR" ] && ! grep -qs '^name: java-spec$' "$SKILL_DIR/SKILL.md"; then
    fail "$SKILL_DIR exists and is not java-spec. Nothing was changed."
  fi
  if [ -e "$AGENT_FILE" ] && ! grep -qs '^name: java-spec-engineer$' "$AGENT_FILE"; then
    fail "$AGENT_FILE exists and is not the java-spec agent. Nothing was changed."
  fi
fi

if $WITH_ATHENA; then
  for source in "$ATHENA"/agents/*.md; do
    name="$(basename "$source" .md)"
    file="$BASE/agents/$name.md"
    if [ -e "$file" ] && ! grep -qs "agente-atena/references/regras-globais.md" "$file"; then
      fail "$file exists and is not from Athena. Nothing was changed."
    fi
  done
  for source in "$ATHENA"/skills/*/; do
    name="$(basename "$source")"
    folder="$BASE/skills/$name"
    if [ -e "$folder" ] && ! grep -qs "^name: $name$" "$folder/SKILL.md"; then
      fail "$folder exists and is not from Athena. Nothing was changed."
    fi
  done
fi

if $REMOVE; then
  if $WITH_ATHENA; then
    for source in "$ATHENA"/agents/*.md; do
      rm -f "$BASE/agents/$(basename "$source")"
    done
    for source in "$ATHENA"/skills/*/; do
      rm -rf "${BASE:?}/skills/$(basename "$source")"
    done
    echo "Removed Athena from $BASE. java-spec was kept."
  else
    rm -rf "$SKILL_DIR"
    rm -f "$AGENT_FILE"
    echo "Removed java-spec from $BASE"
  fi
  exit 0
fi

# Install java-spec.
rm -rf "$SKILL_DIR"
rm -f "$AGENT_FILE"
mkdir -p "$BASE/skills" "$BASE/agents"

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

# Install Athena when requested.
if $WITH_ATHENA; then
  for source in "$ATHENA"/agents/*.md; do
    dest="$BASE/agents/$(basename "$source")"
    rm -f "$dest"
    if $LINK; then ln -s "$source" "$dest"; else cp "$source" "$dest"; fi
  done
  for source in "$ATHENA"/skills/*/; do
    name="$(basename "$source")"
    dest="$BASE/skills/$name"
    rm -rf "${dest:?}"
    if $LINK; then ln -s "${source%/}" "$dest"; else cp -R "${source%/}" "$dest"; fi
  done
  echo "Athena: $BASE (18 agents)"
  echo "Start a new session in your tool, then type /agente followed by the request."
else
  echo "Start a new session in Claude Code or Cursor to load them."
fi
