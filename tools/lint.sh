#!/bin/sh
# Lint like CI (CI calls this too, so both lint the same paths).
# luacheck crashes on Lua 5.5; if it does not run, install it for Lua 5.4:
#   luarocks --local --lua-version 5.4 install luacheck
cd "$(dirname "$0")/.."
LC=$(command -v luacheck || echo "$HOME/.luarocks/bin/luacheck")
if ! "$LC" --version >/dev/null 2>&1; then
    echo "luacheck does not run here. Try: luarocks --local --lua-version 5.4 install luacheck" >&2
    exit 2
fi
exec "$LC" lib tools tests profiles setups "$@"
