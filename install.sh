#!/usr/bin/env bash
#
# Set up these dotfiles in a Coder workspace. Coder runs this file by itself:
# `coder dotfiles <repo>` clones the repo to ~/.config/coderv2/dotfiles and runs
# the first install script it finds there (install.sh is first on its list).
#
# Only for Coder workspaces. A Mac uses macos/install.sh, and a whole Ubuntu
# machine is set up from ubuntu/AGENTS.md, which also covers what this script
# leaves out (apt packages, login shell, services).
#
# What a workspace gets here, and what it gets elsewhere:
#   - apt tools and zsh as the login shell: the workspace image
#     (markhougaard/coder-templates, docker/build/Dockerfile)
#   - oh-my-zsh, its plugins, Pure, diff-so-fancy: below (AGENTS.md items 3, 5)
#   - the links: link.sh ubuntu (item 6), with ob skipped (item 11)
#   - Claude Code and tk: below (items 9, 10). The login comes from the template
#     (CLAUDE_CODE_OAUTH_TOKEN), never from this repo
#   - the private claude-config repo, cloned into claude/ like on every machine
#     (README, "Claude Code config"), when GitHub is linked in Coder
#
# No prompts, no sudo. Safe to rerun: every step checks first and changes
# nothing when its result is already there. Coder reruns it on every start.

set -euo pipefail

if [[ -z "${CODER:-}" ]]; then
  echo "install.sh is for Coder workspaces (CODER is not set)." >&2
  echo "Mac: macos/install.sh. Ubuntu machine: apply ubuntu/AGENTS.md." >&2
  exit 1
fi

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"

say() { printf 'dotfiles: %s\n' "$*"; }

# clone <url> <dir>: a shallow clone, only if <dir> isn't a checkout yet.
clone() {
  if [[ -d "$2/.git" ]]; then
    say "ok      ${2/#"$HOME"/\~}"
  else
    git clone --quiet --depth 1 "$1" "$2"
    say "cloned  ${2/#"$HOME"/\~}"
  fi
}

# Item 11: a workspace runs no ob. The skip file has to exist before link.sh.
skip_file="$CONFIG/dotfiles/skip"
mkdir -p "${skip_file%/*}"
if ! grep -qxF '~/.local/bin/ob' "$skip_file" 2>/dev/null; then
  {
    echo "# Coder workspace: no ob here (ubuntu/AGENTS.md item 11). Written by install.sh."
    echo "~/.local/bin/ob"
  } >> "$skip_file"
  say "added   ~/.local/bin/ob to ${skip_file/#"$HOME"/\~}"
fi

# Item 3: oh-my-zsh, plugins and Pure, at the XDG paths .zshrc.pre.local expects.
if [[ -f "$DATA/oh-my-zsh/oh-my-zsh.sh" ]]; then
  say "ok      ~/.local/share/oh-my-zsh"
else
  ZSH="$DATA/oh-my-zsh" RUNZSH=no CHSH=no \
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended --keep-zshrc
  say "installed ~/.local/share/oh-my-zsh"
fi
plugins="$DATA/oh-my-zsh/custom/plugins"
clone https://github.com/zsh-users/zsh-autosuggestions "$plugins/zsh-autosuggestions"
clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$plugins/zsh-syntax-highlighting"
clone https://github.com/agkozak/zsh-z "$plugins/zsh-z"
clone https://github.com/sindresorhus/pure.git "$DATA/zsh/pure"

# Item 5: diff-so-fancy, git's pager in home/.gitconfig.
clone https://github.com/so-fancy/diff-so-fancy.git "$DATA/diff-so-fancy"
mkdir -p "$HOME/.local/bin"
if [[ "$(readlink "$HOME/.local/bin/diff-so-fancy" || true)" != "$DATA/diff-so-fancy/diff-so-fancy" ]]; then
  ln -sfn "$DATA/diff-so-fancy/diff-so-fancy" "$HOME/.local/bin/diff-so-fancy"
  say "linked  ~/.local/bin/diff-so-fancy"
fi

# Item 9: Claude Code, to ~/.local/bin. It updates itself.
if [[ -x "$HOME/.local/bin/claude" ]]; then
  say "ok      ~/.local/bin/claude"
else
  curl -fsSL https://claude.ai/install.sh | bash
  say "installed ~/.local/bin/claude"
fi

# Item 10: tk, the ticket CLI the claude-config hooks and skills call.
if [[ -x "$HOME/.local/bin/ticket" ]]; then
  say "ok      ~/.local/bin/ticket"
else
  curl -fsSL https://raw.githubusercontent.com/wedow/ticket/master/ticket -o "$HOME/.local/bin/ticket"
  chmod +x "$HOME/.local/bin/ticket"
  say "installed ~/.local/bin/ticket"
fi
if [[ "$(readlink "$HOME/.local/bin/tk" || true)" != ticket ]]; then
  ln -sfn ticket "$HOME/.local/bin/tk"
  say "linked  ~/.local/bin/tk"
fi

# claude-config (private): global CLAUDE.md, skills, hooks. The token comes from
# Coder's GitHub external auth through git's GIT_ASKPASS, which Coder sets up.
# Without a linked GitHub account that would wait for a browser login, so check
# first and skip. The template requires the link, so a skip means something's off.
if [[ -d "$REPO/claude/.git" ]]; then
  git -C "$REPO/claude" pull --quiet --ff-only
  say "ok      claude/ (claude-config)"
elif command -v coder >/dev/null && coder external-auth access-token github >/dev/null 2>&1; then
  git clone --quiet https://github.com/markhougaard/claude-config.git "$REPO/claude"
  say "cloned  claude/ (claude-config)"
else
  say "SKIP    claude/ (claude-config): GitHub isn't linked in Coder"
fi

# Item 6: the links, after everything above, so no installer can overwrite a
# linked file. The oh-my-zsh installer writes its own ~/.zshrc on a fresh home;
# link.sh moves it to ~/.local/state/dotfiles/backup/. claude/ is linked when
# it's there (claude/links.conf).
zsh "$REPO/link.sh" ubuntu

# The claude-config hooks, registered in ~/.claude/settings.json as on a Claude
# host (ubuntu/roles/claude-host.md item 5), keeping any keys already there.
# Only when no hooks are registered yet, so a rerun changes nothing.
example="$REPO/claude/settings-hooks.example.json"
settings="$HOME/.claude/settings.json"
if [[ -f "$example" ]]; then
  if [[ -f "$settings" ]] && jq -e '.hooks' "$settings" >/dev/null 2>&1; then
    say "ok      ~/.claude/settings.json hooks"
  else
    mkdir -p "${settings%/*}"
    jq -s '.[0] * .[1]' <(cat "$settings" 2>/dev/null || echo '{}') "$example" > "$settings.new"
    mv "$settings.new" "$settings"
    say "merged  claude-config hooks into ~/.claude/settings.json"
  fi
fi
