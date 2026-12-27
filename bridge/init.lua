-- Loads the language chosen in config.lua, fills in every '@key' written in the settings and finds out what the server uses.
-- '@item.water' in a config file becomes the text of "item.water" in locales/<language>.json.
local config = require 'shared.settings'

lib.locale(config.language)

local function translate(list)
    for key, value in pairs(list) do
        if type(value) == 'table' then
            translate(value)
        elseif type(value) == 'string' and value:sub(1, 1) == '@' then
            list[key] = locale(value:sub(2))
        end
    end
end
translate(config)

Bridge = {}

---@return boolean runs, or is about to
function Bridge.runs(name)
    local state = GetResourceState(name)
    return state == 'started' or state == 'starting'
end

-- 'auto' takes the first one that runs. One that is installed but starts later counts too
local function choose(wanted, list, default)
    if wanted ~= 'auto' and wanted ~= nil then return wanted end
    for _, name in ipairs(list) do if Bridge.runs(name) then return name end end
    for _, name in ipairs(list) do if GetResourceState(name) ~= 'missing' then return name end end
    return default
end

local CORES = { qbx_core = 'qbx', ['qb-core'] = 'qb', es_extended = 'esx' }
local core = choose(config.framework, { 'qbx_core', 'qb-core', 'es_extended' }, 'none')
Bridge.framework = CORES[core] or core
Bridge.inventory = choose(config.inventory, { 'ox_inventory', 'qs-inventory', 'ps-inventory', 'qb-inventory' }, 'none')
Bridge.target = choose(config.target, { 'ox_target', 'qb-target' }, 'key')
Bridge.garageScript = config.garage and choose(config.garage, { 'qbx_garages' }, 'builtin') or false

local police = {}
for _, name in ipairs(config.police.jobs) do police[name] = true end
function Bridge.isPolice(name, kind) return kind == 'leo' or police[name] == true end

-- The script that plays links right now. 'builtin' is the page of this script, it knows only direct links
function Bridge.musicScript()
    local wanted = config.music.script
    if wanted ~= 'auto' then return wanted end
    for _, name in ipairs({ 'mx-surround', 'evo_sound', 'msk_sounds', 'high_3dsounds', 'xsound' }) do if Bridge.runs(name) then return name end end
    return 'builtin'
end

-- Sites whose links can be played with it
function Bridge.musicSites()
    if not config.music.links then return {} end
    local builtin, list = Bridge.musicScript() == 'builtin', {}
    for _, site in ipairs(config.music.sites) do
        if not builtin or not (site:find('youtu') or site:find('soundcloud') or site:find('spotify')) then list[#list + 1] = site end
    end
    return list
end
