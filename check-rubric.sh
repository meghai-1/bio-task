#!/bin/bash
# Usage: ./check-rubric.sh claude <task-folder>   Claude Code reviews your task against bio-rubric.toml.
#        ./check-rubric.sh codex <task-folder>    Codex reviews it.
#        ./check-rubric.sh gemini <task-folder>   Gemini 4 Hydrogen reviews it, in opencode.
# Claude Code and Codex run on your Claude or ChatGPT plan, or on an API key if you've set one.
# Gemini runs through OpenRouter, on your OpenRouter key.
# Results go to jobs/<job>/check_report.json.
# To use another model, add it after the folder: ./check-rubric.sh claude my-task -m claude-opus-5-5
set -u

here=$(cd "$(dirname "$0")" && pwd)
usage="Usage: ./check-rubric.sh claude|codex|gemini <task-folder>"
reviewer="${1:-}"
task="${2:-}"
case "$reviewer" in claude | codex | gemini) ;; *) echo "$usage"; exit 2 ;; esac
[ -n "$task" ] || { echo "$usage"; exit 2; }
shift 2
task="${task%/}"
[ -f "$task/task.toml" ] || { echo "No task.toml in $task"; exit 2; }
harbor_version=0.25.0
command -v harbor >/dev/null || { echo "Harbor isn't installed. Run: uv tool install harbor==$harbor_version"; exit 2; }
found=$(harbor --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+[0-9A-Za-z.+-]*' | head -n 1)
[ "$found" = "$harbor_version" ] || { echo "This needs Harbor $harbor_version, and yours is version ${found:-unknown}. Run: uv tool install harbor==$harbor_version"; exit 2; }
docker info >/dev/null 2>&1 || { echo "Docker isn't running."; exit 2; }

# Harbor installs its own copy of the agent in a container and signs it in for you.
case "$reviewer" in
claude)
  if [ -n "${CLAUDE_CODE_OAUTH_TOKEN:-}" ]; then
    # Use your Claude plan, even if ANTHROPIC_API_KEY is also set.
    export CLAUDE_FORCE_OAUTH=1
  elif [ -z "${ANTHROPIC_API_KEY:-}" ]; then
    echo "Claude Code needs a sign-in token. In a terminal, run: claude setup-token"
    echo "Then run: export CLAUDE_CODE_OAUTH_TOKEN=<the token it prints>"
    echo "No claude command? Install the Claude Code CLI first: https://code.claude.com/docs/en/setup"
    exit 2
  fi
  agent=(-a claude-code -m claude-sonnet-5-5)
  ;;
codex)
  # Codex's ChatGPT sign-in, shared by the VS Code extension and the CLI.
  auth="${CODEX_HOME:-$HOME/.codex}/auth.json"
  if [ -f "$auth" ]; then
    export CODEX_AUTH_JSON_PATH="$auth"
  elif [ -z "${OPENAI_API_KEY:-}" ]; then
    echo "Codex isn't signed in. Sign in with ChatGPT in the Codex panel in VS Code, then run this again."
    echo "Already signed in? Then Codex keeps your sign-in in the system keychain, which this can't read."
    echo "Use an OpenAI API key instead: export OPENAI_API_KEY=<your-key>"
    exit 2
  fi
  agent=(-a codex -m openai/gpt-6.2-sol)
  ;;
gemini)
  [ -n "${OPENROUTER_API_KEY:-}" ] || { echo "Set your OpenRouter key first: export OPENROUTER_API_KEY=<your-openrouter-key>"; exit 2; }
  # opencode at the version run-neon.sh uses. The config tells it Hydrogen's limits and turns off
  # snapshots, which make runs end with an error.
  opencode_config='{"snapshot":false,"provider":{"openrouter":{"models":{"google/gemini-4-hydrogen":{"limit":{"context":1048576,"output":65536}}}}}}'
  agent=(-a opencode -m openrouter/google/gemini-4-hydrogen --ak version=1.19.6 --ak "opencode_config=$opencode_config")
  ;;
esac

# Installing the agent downloads hundreds of packages. Allow 18 minutes instead of Harbor's 6,
# and try again, up to 2 more times, if a download fails.
config=$(mktemp)
trap 'rm -f "$config"' EXIT
cat >"$config" <<'YAML'
agent_setup_timeout_multiplier: 3
retry:
  max_retries: 2
  include_exceptions: [NetworkConnectionError]
YAML

# The agent reads a copy of your task in its own container, with internet so it can reach its
# model. It never runs your task. auto_mounting saves the agent's logs as it works.
harbor check -r "$here/bio-rubric.toml" "${agent[@]}" -c "$config" --ek auto_mounting=true "$@" "$task"
