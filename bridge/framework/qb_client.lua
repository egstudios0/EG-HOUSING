-- qbx_core and qb-core, client side. For another framework copy this file and keep the names of the functions.
if Bridge.framework ~= 'qbx' and Bridge.framework ~= 'qb' then return end
local empty = {}
local data

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function() data = empty end)
RegisterNetEvent('QBCore:Player:SetPlayerData', function(value) data = value end)

-- Read on first use, so the script can start before the framework does
local function read()
    if Bridge.framework == 'qbx' then return exports.qbx_core:GetPlayerData() end
    return exports['qb-core']:GetCoreObject().Functions.GetPlayerData()
end

-- A new table arrives with every change, so comparing two results tells if anything changed
function Bridge.data()
    if not data then
        local ok, result = pcall(read)
        if ok and type(result) == 'table' then data = result end
    end
    return data or empty
end

---@param account 'cash' | 'bank'
function Bridge.money(account)
    local money = Bridge.data().money
    return money and money[account] or 0
end

function Bridge.meta(key)
    local metadata = Bridge.data().metadata
    return metadata and metadata[key]
end

function Bridge.down()
    return IsEntityDead(cache.ped) or Bridge.meta('isdead') or Bridge.meta('inlaststand') or false
end

---@return string name, number grade, string? kind 'leo' for the police
function Bridge.job()
    local job = Bridge.data().job or {}
    return job.name, type(job.grade) == 'table' and job.grade.level or 0, Bridge.isPolice(job.name, job.type) and 'leo' or job.type
end

function Bridge.id() return Bridge.data().citizenid end

---@param handler fun()
function Bridge.onReady(handler) RegisterNetEvent('QBCore:Client:OnPlayerLoaded', handler) end

-- The framework asks for the first home of a new character. finish() tells it that the character is ready
---@param handler fun(finish: fun())
function Bridge.onNew(handler)
    RegisterNetEvent('apartments:client:setupSpawnUI', function()
        if Bridge.runs('qbx_properties') or Bridge.runs('qb-apartments') then return end
        handler(function()
            TriggerServerEvent('QBCore:Server:OnPlayerLoaded')
            TriggerEvent('QBCore:Client:OnPlayerLoaded')
        end)
    end)
end
