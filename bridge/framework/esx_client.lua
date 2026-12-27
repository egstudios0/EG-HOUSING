-- es_extended (ESX Legacy 1.10 or newer), client side.
if Bridge.framework ~= 'esx' then return end
local empty = {}
local data

local function update(key, value)
    local copy = {}
    for name, old in pairs(data or empty) do copy[name] = old end
    copy[key] = value
    data = copy
end

RegisterNetEvent('esx:playerLoaded', function(player) data = player end)
RegisterNetEvent('esx:onPlayerLogout', function() data = empty end)
RegisterNetEvent('esx:setJob', function(job) update('job', job) end)
RegisterNetEvent('esx:setAccountMoney', function(account)
    local list = {}
    for i, old in ipairs(Bridge.data().accounts or empty) do list[i] = old.name == account.name and account or old end
    update('accounts', list)
end)

-- A new table arrives with every change, so comparing two results tells if anything changed
function Bridge.data()
    if not data then
        local ok, core = pcall(function() return exports.es_extended:getSharedObject() end)
        if ok and core and core.PlayerLoaded then data = core.PlayerData end
    end
    return data or empty
end

---@param account 'cash' | 'bank'
function Bridge.money(account)
    local name = account == 'cash' and 'money' or account
    for _, entry in pairs(Bridge.data().accounts or empty) do if entry.name == name then return entry.money end end
    return 0
end

function Bridge.meta(key)
    local metadata = Bridge.data().metadata
    return metadata and metadata[key]
end

function Bridge.down() return IsEntityDead(cache.ped) or LocalPlayer.state.isDead == true end

---@return string name, number grade, string? kind 'leo' for the police
function Bridge.job()
    local job = Bridge.data().job or {}
    return job.name, tonumber(job.grade) or 0, Bridge.isPolice(job.name) and 'leo' or nil
end

function Bridge.id() return Bridge.data().identifier end

---@param handler fun()
function Bridge.onReady(handler) RegisterNetEvent('esx:playerLoaded', function() handler() end) end

-- New characters of ESX first choose their looks, so the first home is only given to them and shown on the map
function Bridge.onNew(handler)
    RegisterNetEvent('esx:playerLoaded', function(_, new) if new then handler() end end)
end
