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

# Item 6: the links. Last, so nothing above can overwrite a linked file. The
# oh-my-zsh installer writes its own ~/.zshrc on a fresh home; link.sh moves it
# to ~/.local/state/dotfiles/backup/.
zsh "$REPO/link.sh" ubuntu
