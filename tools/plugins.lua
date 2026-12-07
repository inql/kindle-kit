-- Plugin catalog (profiles/<name>/plugins.lua): which plugins a deploy installs,
-- which the user picked, and what that means for each setup.
-- usage: luajit tools/plugins.lua <profile dir> plan|optional|save
--   plan      one line per catalog plugin: id zip owner yes|no (picked)
--   optional  one line per optional plugin: id on|off label (current choice)
--   save      write the current choice into config/local.lua
-- The choice: KK_PICKED (comma list) or plugins in config/local.lua or the
-- catalog defaults, then KK_WITH / KK_WITHOUT on top. KK_LOCAL overrides the
-- local.lua path (tests).
local M = {}

local OWNERS = { pinned = true, device = true }

-- Errors in a catalog, as strings. zips: set of names in vendor.lock.
function M.validate(catalog, zips, setups)
    local errs, seen, known = {}, {}, {}
    for _, s in ipairs(setups) do known[s] = true end
    for i, p in ipairs(catalog) do
        local id = p.id or ("#" .. i)
        if type(p.id) ~= "string" then errs[#errs + 1] = id .. ": no id" end
        if seen[id] then errs[#errs + 1] = id .. ": listed twice" end
        seen[id] = true
        if not zips[p.zip or ""] then errs[#errs + 1] = id .. ": zip not in vendor.lock: " .. tostring(p.zip) end
        if not OWNERS[p.owner or ""] then errs[#errs + 1] = id .. ": unknown owner: " .. tostring(p.owner) end
        if type(p.modes) ~= "table" or #p.modes == 0 then errs[#errs + 1] = id .. ": no modes" end
        for _, m in ipairs(p.modes or {}) do
            if not known[m] then errs[#errs + 1] = id .. ": unknown mode: " .. tostring(m) end
        end
        for m in pairs(p.config or {}) do
            if not known[m] then errs[#errs + 1] = id .. ": config for unknown mode: " .. tostring(m) end
        end
    end
    return errs
end

local function by_id(catalog)
    local t = {}
    for _, p in ipairs(catalog) do t[p.id] = p end
    return t
end

-- Picked ids as a set. saved: list or nil (nil = catalog defaults).
-- Required plugins are always picked. Unknown ids are an error.
function M.resolve(catalog, saved, with, without)
    local ids, picked = by_id(catalog), {}
    local function check(id)
        if not ids[id] then error("unknown plugin: " .. id, 0) end
    end
    if saved then
        for _, id in ipairs(saved) do check(id); picked[id] = true end
    else
        for _, p in ipairs(catalog) do picked[p.id] = p.default or nil end
    end
    for _, id in ipairs(with or {}) do check(id); picked[id] = true end
    for _, id in ipairs(without or {}) do
        check(id)
        if ids[id].required then error(id .. " is required", 0) end
        picked[id] = nil
    end
    for _, p in ipairs(catalog) do
        if p.required then picked[p.id] = true end
    end
    return picked
end

local function has(list, x)
    for _, v in ipairs(list) do if v == x then return true end end
    return false
end

-- Plugin ids to disable in one setup: not picked, or not made for it.
function M.disabled(catalog, picked, mode)
    local out = {}
    for _, p in ipairs(catalog) do
        if not picked[p.id] or not has(p.modes, mode) then out[p.id] = true end
    end
    return out
end

-- Let each picked plugin change a setup's config (the table from the profile's config/<setup>.lua).
function M.configure(catalog, picked, mode_name, mode)
    for _, p in ipairs(catalog) do
        local fn = picked[p.id] and p.config and p.config[mode_name]
        if fn then fn(mode) end
    end
    return mode
end

-- Ids in catalog order.
function M.list(catalog, picked)
    local out = {}
    for _, p in ipairs(catalog) do
        if picked[p.id] then out[#out + 1] = p.id end
    end
    return out
end

local function split(s)
    local out = {}
    for x in (s or ""):gmatch("[^,%s]+") do out[#out + 1] = x end
    return out
end

function M.local_path(profile)
    return os.getenv("KK_LOCAL") or (profile .. "/config/local.lua")
end

-- The saved choice from local.lua, or nil.
function M.saved(profile)
    local ok, t = pcall(dofile, M.local_path(profile))
    return ok and type(t) == "table" and t.plugins or nil
end

-- The current choice for a profile, from the environment and local.lua.
function M.current(profile, catalog)
    local picked = os.getenv("KK_PICKED")
    local saved = picked and split(picked) or M.saved(profile)
    return M.resolve(catalog, saved, split(os.getenv("KK_WITH")), split(os.getenv("KK_WITHOUT")))
end

-- Text of local.lua with the plugins line set; other lines stay as they are.
function M.with_plugins_line(src, ids)
    local quoted = {}
    for _, id in ipairs(ids) do quoted[#quoted + 1] = string.format("%q", id) end
    local line = "    plugins = { " .. table.concat(quoted, ", ") .. " },   -- ./deploy.sh --pick"
    if not src or not src:match("return%s*{") then return "return {\n" .. line .. "\n}\n" end
    local out, n = src:gsub("\n[ \t]*plugins%s*=[^\n]*", "\n" .. line, 1)
    if n > 0 then return out end
    return (src:gsub("(return%s*{)", "%1\n" .. line, 1))
end

local function load_catalog(profile)
    local f = io.open(profile .. "/plugins.lua")
    if not f then return nil end
    f:close()
    return dofile(profile .. "/plugins.lua")
end
M.load_catalog = load_catalog

if arg and arg[0] and arg[0]:match("plugins%.lua$") then
    local profile, cmd = arg[1], arg[2]
    local catalog = profile and load_catalog(profile)
    if not catalog then
        io.stderr:write("usage: luajit tools/plugins.lua <profile dir> plan|optional|save (profile needs plugins.lua)\n")
        os.exit(2)
    end
    local ok, picked = pcall(M.current, profile, catalog)
    if not ok then io.stderr:write(picked .. "\n"); os.exit(1) end
    if cmd == "plan" then
        for _, p in ipairs(catalog) do
            print(p.id, p.zip, p.owner, picked[p.id] and "yes" or "no")
        end
    elseif cmd == "optional" then
        for _, p in ipairs(catalog) do
            if not p.required then print(p.id, picked[p.id] and "on" or "off", p.label or p.id) end
        end
    elseif cmd == "save" then
        local path = M.local_path(profile)
        local f = io.open(path)
        local src = f and f:read("*a")
        if f then f:close() end
        f = assert(io.open(path, "w"))
        f:write(M.with_plugins_line(src, M.list(catalog, picked)))
        f:close()
        print("saved plugin choice in " .. path)
    else
        io.stderr:write("unknown command: " .. tostring(cmd) .. "\n")
        os.exit(2)
    end
end

return M
