#!/usr/bin/env bash
# @resurrect-hook-post-restore-all. resurrect saves workmux's sidebar pane
# like any other and restores it as an empty shell, while workmux's own tmux
# hooks open a fresh sidebar in every restored window: one ghost pane per
# window. Drop the pane restored from each saved "workmux" pane, then put the
# window back to the layout it was saved with, the live sidebar standing in
# for the saved one. Rescaling what is left (tmux-layout-after-sidebar-remove.py)
# is only the fallback: it cannot know which pane the space came from, and
# handed it to the pane beside the sidebar.
# resurrect's own default, not XDG: it never looks there unless told to.
dir=$(tmux show -gqv @resurrect-dir)
last=${dir:-$HOME/.tmux/resurrect}/last
[ -f "$last" ] || exit 0

# The window's saved layout with its pane ids swapped for the live ones, pane
# for pane in index order; nothing when the pane counts differ.
saved_layout() {
  local win=$1 sess idx saved ids
  read -r sess idx < <(tmux display -p -t "$win" '#{session_name} #{window_index}')
  saved=$(awk -F'\t' -v s="$sess" -v w="$idx" '$1 == "window" && $2 == s && $3 == w { print $7 }' "$last")
  [ -n "$saved" ] || return 0
  ids=$(tmux list-panes -t "$win" -F '#{pane_index} #{pane_id}' | sort -n | awk '{ print $2 }' | jq -R . | jq -sc .)
  jq -c --argjson ids "$ids" '
    ([.. | objects | select(.t == "p") | .i] | sort) as $is
    | if ($is | length) != ($ids | length) then empty else
        def ids: if .t == "p" then .i as $me | .I = $ids[$is | map(. == $me) | index(true)] else .c |= map(ids) end;
        .L |= ids
      end' <<<"$saved" 2>/dev/null
}

# Saved pane lines: pane, session, window, ..., pane_index ($6), ..., command ($10).
awk -F'\t' '$1 == "pane" && $10 == "workmux" { print "pane-" $2 ":" $3 "." $6 }' "$last" |
  while read -r tag; do
    # Restored panes are started as `cat '.../<tag>'; exec ...`. Never kill a window's last pane.
    tmux list-panes -a -F '#{window_id} #{pane_id} #{window_panes} #{pane_start_command}' |
      awk -v t="$tag'" '$3 > 1 && index($0, t) { print $1, $2 }' |
      while read -r win pane; do
        # workmux opens the live sidebar from a background hook; wait for it so
        # the layout is applied after it has taken its space, not before.
        for _ in $(seq 20); do
          live=$(tmux list-panes -t "$win" -F '#{pane_id} #{pane_current_command}' | awk '$2 == "workmux" { print $1 }')
          [ -n "$live" ] && break
          sleep 0.5
        done
        # shellcheck disable=SC2086 # one word per pane id
        fallback=$(tmux-layout-after-sidebar-remove.py "$win" "$pane" $live 2>/dev/null || true)
        tmux kill-pane -t "$pane" 2>/dev/null || true
        layout=$(saved_layout "$win")
        [ -n "$layout" ] || layout=$fallback
        [ -z "$layout" ] || tmux select-layout -t "$win" "$layout" 2>/dev/null || true
      done
  done
