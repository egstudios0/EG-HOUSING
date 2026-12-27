-- Small things from other scripts, server side: bank statements, police calls and the report in the console. Every one is optional.
local config = require 'shared.settings'

-- A line in the bank app. Add your own banking script here
---@param kind 'withdraw' | 'deposit'
function Bridge.statement(citizenid, title, amount, message, kind)
    if Bridge.runs('Renewed-Banking') then
        pcall(function() exports['Renewed-Banking']:handleTransaction(citizenid, title, amount, message, title, citizenid, kind) end)
    elseif Bridge.runs('qb-banking') then
        pcall(function() exports['qb-banking']:CreateBankStatement(citizenid, 'checking', amount, message or title, kind, 'player') end)
    end
end

-- Players who hear nothing from Bridge.dispatch: every officer on duty
function Bridge.tellPolice(handler)
    local _, list = Bridge.police()
    for _, source in ipairs(list or {}) do handler(source) end
end

-- A call to the police. Add your own dispatch script here
---@param text string
---@param coords vector3
function Bridge.dispatch(text, coords)
    if Bridge.runs('cd_dispatch') then
        TriggerClientEvent('cd_dispatch:AddNotification', -1, {
            job_table = config.police.jobs, coords = coords, title = locale('bridge.call'), message = text, flash = 0, unique_id = tostring(math.random(1000000, 9999999)), sound = 1,
            blip = { sprite = 161, scale = 1.0, colour = 1, flashes = false, text = text, time = 5, radius = 0 },
        })
    elseif Bridge.runs('ps-dispatch') then
        TriggerEvent('ps-dispatch:server:notify', { message = text, codeName = 'houserobbery', code = '10-31', icon = 'fas fa-house', priority = 2, coords = coords, jobs = { 'leo', 'police' }, alert = { radius = 0, sprite = 161, color = 1, scale = 1.0, length = 2 } })
    elseif Bridge.runs('qbx_police') or Bridge.runs('qb-policejob') then
        TriggerEvent('police:server:policeAlert', text, nil, nil, coords)
    else
        Bridge.tellPolice(function(source) TriggerClientEvent('eg-housing:police', source, text, coords) end)
    end
end

-- Hour of the game's clock. Without Renewed-Weathersync a player on the street is asked, people in a home see another clock
function Bridge.hour(isInside)
    local time = GlobalState.currentTime
    if type(time) == 'table' and time.hour then return time.hour end
    for _, source in ipairs(GetPlayers()) do
        if not isInside[tonumber(source)] then
            local ok, hour = pcall(lib.callback.await, 'eg-housing:hour', tonumber(source))
            if ok and hour then return hour end
        end
    end
    return 12
end

-- ---- What was found, so a mistake in the setup shows up at once ----

CreateThread(function()
    Wait(3000)
    local music = Bridge.musicScript()
    lib.print.info(('framework %s | inventory %s | target %s | garage %s | music %s | language %s'):format(Bridge.framework, Bridge.inventory, Bridge.target, tostring(Bridge.garageScript), music, config.language))
    if Bridge.framework == 'none' then lib.print.error('No framework found. Start qbx_core, qb-core or es_extended before eg-housing, or set framework in config.lua.') end
    if Bridge.inventory == 'none' then lib.print.error('No inventory found. Storage, safes and cooking need ox_inventory, qb-inventory, ps-inventory or qs-inventory.')
    elseif not Bridge.runs(Bridge.inventory) then lib.print.error(('%s does not run. Put "ensure %s" above "ensure eg-housing" in server.cfg.'):format(Bridge.inventory, Bridge.inventory)) end
    if not LoadResourceFile(cache.resource, ('locales/%s.json'):format(config.language)) then lib.print.error(('locales/%s.json does not exist. Change language in config.lua.'):format(config.language)) end
    if cache.resource ~= 'eg-housing' then lib.print.error('The folder must be called eg-housing.') end
    for _, name in ipairs({ 'qbx_properties', 'qb-houses', 'qb-apartments', 'esx_property', 'ps-housing', 'qs-housing' }) do
        if Bridge.runs(name) then lib.print.warn(('%s runs too. Two housing scripts get in each other\'s way, remove "ensure %s" from server.cfg.'):format(name, name)) end
    end
    if music == 'builtin' and config.music.links then lib.print.info('YouTube links need a sound script, xsound is free: https://github.com/Xogy/xsound') end
end)
