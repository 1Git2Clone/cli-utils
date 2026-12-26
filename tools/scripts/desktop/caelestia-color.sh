#!/usr/bin/env bash
# Print hex colours (with leading #) from the *live* Caelestia scheme, one per
# line, read fresh from disk on every call so callers stay in sync with
# whatever scheme is currently active (no baked-in hex, no reload hooks).
# Several keys in one call cost one process, not one each (popups call it hot).
# Usage: caelestia-color.sh <key>...   e.g. primary secondary primaryFixedDim
#
# Without caelestia (a terminal-only machine) the same keys come from a static
# scheme.json in caelestia's format, which dotfiles-term installs.
scheme="$HOME/.local/state/caelestia/scheme.json"
[ -r "$scheme" ] || scheme="${XDG_CONFIG_HOME:-$HOME/.config}/term-colors/scheme.json"
jq -r '.colours as $c | $ARGS.positional[] | "#" + $c[.]' "$scheme" --args "$@"
