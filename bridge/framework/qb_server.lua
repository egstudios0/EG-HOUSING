-- qbx_core and qb-core, server side. For another framework copy this file and keep the names of the functions.
if Bridge.framework ~= 'qbx' and Bridge.framework ~= 'qb' then return end
local qbx = Bridge.framework == 'qbx' and exports.qbx_core

-- Read when needed, so the script can start before the framework does
local shared
local function qb()
    shared = shared or exports['qb-core']:GetCoreObject()
    return shared
end

local function get(source)
    if qbx then return qbx:GetPlayer(source) end
    return qb().Functions.GetPlayer(source)
end

local function wrap(player)
    local data = player and player.PlayerData
    if not data then return end
    local metadata, info, job = data.metadata or {}, data.charinfo or {}, data.job or {}
    return {
        id = data.citizenid,
        first = info.firstname,
        last = info.lastname,
        female = info.gender == 1,
        police = Bridge.isPolice(job.name, job.type),
        duty = job.onduty or false,
        down = metadata.isdead or metadata.inlaststand or false,
        cuffed = metadata.ishandcuffed or false,
        stress = metadata.stress or 0,
        job = job.name,
        grade = type(job.grade) == 'table' and job.grade.level or 0,
    }
end

---@return table? player { id, first, last, female, police, duty, down, cuffed, stress }
function Bridge.player(source) return wrap(get(source)) end

---@return table<number, table> players by server id
function Bridge.players()
    local list = {}
    for source, player in pairs(qbx and qbx:GetQBPlayers() or qb().Functions.GetQBPlayers()) do
        list[source] = wrap(player)
    end
    return list
end

-- Unconscious or cuffed players cannot use the script
function Bridge.unable(source)
    local player = Bridge.player(source)
    return not player or player.down or player.cuffed
end

---@param account 'cash' | 'bank'
function Bridge.money(source, account)
    local player = get(source)
    return player and player.PlayerData.money[account] or 0
end

-- The balance is checked here because the framework lets the bank go below zero
function Bridge.pay(source, account, amount, reason)
    local player = get(source)
    if not player or (player.PlayerData.money[account] or 0) < amount then return false end
    return player.Functions.RemoveMoney(account, amount, reason) and true or false
end

function Bridge.give(source, account, amount, reason)
    local player = get(source)
    return player and player.Functions.AddMoney(account, amount, reason) and true or false
end

-- Money of a character that may be offline. Never goes below zero
---@return boolean paid
function Bridge.charge(citizenid, amount, reason)
    if amount <= 0 then return true end
    if qbx then
        local money = qbx:GetMoney(citizenid, 'bank')
        if not money or money < amount then return false end
        return qbx:RemoveMoney(citizenid, 'bank', amount, reason) and true or false
    end
    local player = qb().Functions.GetPlayerByCitizenId(citizenid) or qb().Functions.GetOfflinePlayerByCitizenId(citizenid)
    if not player or (player.PlayerData.money.bank or 0) < amount then return false end
    local ok = player.Functions.RemoveMoney('bank', amount, reason)
    if ok and player.Offline then player.Functions.Save() end
    return ok and true or false
end

function Bridge.credit(citizenid, amount, reason)
    if amount <= 0 then return true end
    if qbx then return qbx:AddMoney(citizenid, 'bank', amount, reason) and true or false end
    local player = qb().Functions.GetPlayerByCitizenId(citizenid) or qb().Functions.GetOfflinePlayerByCitizenId(citizenid)
    if not player then return false end
    player.Functions.AddMoney('bank', amount, reason)
    if player.Offline then player.Functions.Save() end
    return true
end

---@return number? source
function Bridge.source(citizenid)
    for source, player in pairs(Bridge.players()) do
        if player.id == citizenid then return source end
    end
end

function Bridge.setMeta(source, key, value)
    local player = get(source)
    if player then player.Functions.SetMetaData(key, value) end
end

function Bridge.getMeta(source, key)
    local player = get(source)
    return player and player.PlayerData.metadata and player.PlayerData.metadata[key]
end

function Bridge.addJob(name, job)
    if qbx then return qbx:CreateJob(name, job, false) end
    local grades = {}
    for level, grade in pairs(job.grades) do grades[tostring(level)] = grade end
    job.grades = grades
    exports['qb-core']:AddJob(name, job)
end

function Bridge.setBucket(source, bucket)
    if qbx then return qbx:SetPlayerBucket(source, bucket) end
    SetPlayerRoutingBucket(source, bucket)
end

-- Takes stress away
function Bridge.calm(source, amount)
    local player = get(source)
    local stress = player and player.PlayerData.metadata and player.PlayerData.metadata.stress or 0
    if stress > 0 then player.Functions.SetMetaData('stress', math.max(0, stress - amount)) end
end

---@return number count, number[] sources police on duty
function Bridge.police()
    if qbx then return qbx:GetDutyCountType('leo') end
    local list = {}
    for source, player in pairs(Bridge.players()) do if player.police and player.duty then list[#list + 1] = source end end
    return #list, list
end

function Bridge.onLoad(handler)
    RegisterNetEvent('QBCore:Server:OnPlayerLoaded', function() handler(source) end)
end

function Bridge.onUnload(handler)
    AddEventHandler('QBCore:Server:OnPlayerUnload', function(id) handler(id or source) end)
end

function Bridge.onDelete(handler)
    AddEventHandler('qbx_core:server:characterDeleted', handler)
end

-- Where the characters are kept: table and column
Bridge.people = { 'players', 'citizenid' }

-- The spawn menu of qbx_core asks for the last home with this event. Elsewhere the script puts people back into it itself
Bridge.asksForHome = qbx ~= false and 'qbx_properties:server:enterProperty' or nil
