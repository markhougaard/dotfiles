#!/bin/sh
#
# tmux command palette: pick an action from palette.tsv with fzf and print its
# tmux command. A filter: the list goes in, one command comes out on stdout.
#
#   palette.sh                   # interactive (prefix k runs this in a popup)
#   palette.sh --query split     # extra arguments go to fzf
#   palette.sh --filter zoom     # non-interactive: print the first match
#
# Each line of the list is <label><TAB><tmux command>; # comments and blank
# lines are skipped. TMUX_PALETTE overrides the list's path.
#
# It prints rather than runs: the tmux binding sources the output after the
# popup has closed, so commands that open a popup or a prompt of their own work.

list="${TMUX_PALETTE:-${XDG_CONFIG_HOME:-$HOME/.config}/tmux/palette.tsv}"

if [ ! -r "$list" ]; then
  echo "palette: no list at $list" >&2
  exit 1
fi

grep -v -e '^#' -e '^[[:space:]]*$' "$list" \
  | fzf --delimiter='	' --with-nth=1 --prompt='> ' --reverse --no-info "$@" \
  | head -n 1 \
  | cut -f 2-
