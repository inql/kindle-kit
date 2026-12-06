-- Read, merge and write KOReader-style Lua settings files ("return { ... }").
-- Pure Lua, runs on LuaJIT (device, tools) and Lua 5.x (tests).
local M = {}

-- In a spec: remove this key from the target.
M.DEL = setmetatable({}, { __tostring = function() return "DEL" end })

local REPLACE = setmetatable({}, { __mode = "k" })

-- In a spec: put this table in as it is, do not merge into the target's table.
function M.replace(t)
    REPLACE[t] = true
    return t
end

function M.is_array(t)
    if type(t) ~= "table" then return false end
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n > 0 and n == #t
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end
M.copy = copy

-- New table: target with spec applied. Maps merge key by key; arrays and
-- replace() tables overwrite; DEL removes. Inputs are not changed.
function M.merge(target, spec)
    local out = copy(target) or {}
    for k, v in pairs(spec) do
        if v == M.DEL then
            out[k] = nil
        elseif type(v) == "table" and not REPLACE[v] and not M.is_array(v)
                and type(out[k]) == "table" and not M.is_array(out[k]) then
            out[k] = M.merge(out[k], v)
        elseif type(v) == "table" and not REPLACE[v] and not M.is_array(v) and out[k] == nil then
            out[k] = M.merge({}, v)   -- a new table: DEL inside still removes, never becomes {}
        else
            out[k] = copy(v)
        end
    end
    return out
end

local function key_less(a, b)
    if type(a) == type(b) then return a < b end
    return type(a) == "number"
end

function M.serialize(v, indent)
    indent = indent or ""
    local t = type(v)
    if t == "string" then return string.format("%q", v) end
    if t == "number" or t == "boolean" then return tostring(v) end
    if t ~= "table" then error("cannot serialize " .. t) end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, key_less)
    if #keys == 0 then return "{}" end
    local inner = indent .. "    "
    local out = { "{\n" }
    for _, k in ipairs(keys) do
        local ks = type(k) == "number" and ("[" .. k .. "]") or ("[" .. string.format("%q", k) .. "]")
        out[#out + 1] = inner .. ks .. " = " .. M.serialize(v[k], inner) .. ",\n"
    end
    out[#out + 1] = indent .. "}"
    return table.concat(out)
end

-- Paths whose values differ between a and b, sorted ("a.b.c").
function M.diff(a, b, prefix, out)
    out = out or {}
    prefix = prefix or ""
    if type(a) == "table" and type(b) == "table" then
        local keys = {}
        for k in pairs(a) do keys[k] = true end
        for k in pairs(b) do keys[k] = true end
        for k in pairs(keys) do
            M.diff(a[k], b[k], prefix == "" and tostring(k) or (prefix .. "." .. tostring(k)), out)
        end
    elseif a ~= b then
        out[#out + 1] = prefix
    end
    if prefix == "" then table.sort(out) end
    return out
end

-- Load a settings file without running it as part of our environment.
-- Returns the table and the file's first comment line (kept on save).
function M.load(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local src = f:read("*a")
    f:close()
    local chunk, err
    if setfenv then
        chunk, err = loadstring(src, "=" .. path)
        if chunk then setfenv(chunk, {}) end
    else
        chunk, err = load(src, "=" .. path, "t", {})
    end
    if not chunk then error(err) end
    local ok, t = pcall(chunk)
    if not ok or type(t) ~= "table" then error(path .. ": not a settings table") end
    return t, src:match("^(%-%-[^\n]*)\n")
end

function M.save(path, t, header)
    local tmp = path .. ".kk-new"
    local f = assert(io.open(tmp, "w"))
    f:write((header or "-- we can read Lua syntax here!") .. "\nreturn " .. M.serialize(t) .. "\n")
    f:close()
    assert(os.rename(tmp, path))
end

return M
