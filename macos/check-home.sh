#!/usr/bin/env zsh
#
# Report anything at the top of $HOME that macos/home-allowed doesn't list, and
# anything in ~/.local besides bin, share, state and lib. The macOS version of
# ubuntu/AGENTS.md item 12. macos/verify.sh runs it too.
#
#   ./check-home.sh          # report
#   ./check-home.sh --quiet  # print nothing, just set the exit status
#
# Exit status: 0 = only allowed entries, 1 = something else is there.
#
# For a path it knows (a tool's old default), it says where the path goes now.
# Anything else is new: find out what wrote it, then either set that tool's XDG
# variable in home/.zshrc.pre.local or add it to macos/home-allowed with a reason.

set -uo pipefail

REPO="${0:A:h:h}"
LIST="$REPO/macos/home-allowed"

QUIET=false
for arg in "$@"; do
  case "$arg" in
    --quiet)   QUIET=true ;;
    -h|--help) sed -n '2,14p' "$0"; exit 0 ;;
    *)         print -u2 "unknown argument: $arg"; exit 2 ;;
  esac
done

[[ -r "$LIST" ]] || { print -u2 "cannot read $LIST"; exit 2 }

say() { $QUIET || print -r -- "$@" }

typeset -A allowed
typeset line
while IFS= read -r line || [[ -n "$line" ]]; do
  [[ -z "${line//[[:space:]]/}" || "$line" == \#* ]] && continue
  allowed[${line%%[[:space:]]*}]=1
done < "$LIST"

# Where an old default path goes now. Empty means "not known: investigate".
hint() {
  case "$1" in
    .oh-my-zsh)          print "move to ~/.local/share/oh-my-zsh" ;;
    .zsh)                print "Pure: move .zsh/pure to ~/.local/share/zsh/pure" ;;
    .nvm)                print "move to ~/.local/share/nvm" ;;
    .npm)                print "npm cache: move to ~/.cache/npm" ;;
    .npmrc)              print "move to ~/.config/npm/npmrc, keep mode 600" ;;
    .z)                  print "move to ~/.local/state/zsh/z" ;;
    .zsh_history)        print "move to ~/.local/state/zsh/history" ;;
    .zcompdump*)         print "a cache: delete (rebuilt in ~/.cache/zsh)" ;;
    .zsh_sessions)       print "Terminal.app session restore: delete (~/.zshenv turns it off)" ;;
    .lesshst)            print "move to ~/.local/state/less/history" ;;
    .node_repl_history)  print "move to ~/.local/state/node/repl_history" ;;
    .python_history)     print "move to ~/.local/state/python/history" ;;
    .wget-hsts)          print "move to ~/.local/state/wget/hsts" ;;
    .gitconfig|.gitconfig.local|.gitignore_global|.tmux.conf)
                         print "link.sh moves it to ~/.config/{git,tmux}" ;;
    .dotfiles-backup)    print "move into ~/.local/state/dotfiles/backup" ;;
    .homebrew)           print "move to ~/.config/homebrew (XDG_CONFIG_HOME)" ;;
    .pi)                 print "move .pi/agent to ~/.config/pi/agent (PI_CODING_AGENT_DIR)" ;;
    .llama-cpp)          print "LaunchAgent logs: point StandardOutPath/StandardErrorPath at ~/.local/state/llama.cpp" ;;
    .local/pipx)         print "move to ~/.local/share/pipx (PIPX_HOME), then pipx reinstall-all" ;;
  esac
}

typeset -a found
typeset p name
# (D) includes dot entries; (N) gives nothing rather than an error on no match.
for p in "$HOME"/*(DN); do
  name="${p:t}"
  (( ${+allowed[$name]} )) || found+=("$name")
done
for p in "$HOME"/.local/*(DN); do
  case "${p:t}" in bin|share|state|lib) ;; *) found+=(".local/${p:t}") ;; esac
done

if (( $#found == 0 )); then
  say "home: only allowed entries"
  exit 0
fi

typeset h
say "HOME ($#found) - not in macos/home-allowed:"
for name in $found; do
  h="$(hint "$name")"
  say "  ~/$name${h:+  ->  $h}"
done
exit 1
