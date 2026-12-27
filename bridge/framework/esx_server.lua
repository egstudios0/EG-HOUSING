-- es_extended (ESX Legacy 1.10 or newer), server side.
if Bridge.framework ~= 'esx' then return end

-- Read when needed, so the script can start before the framework does
local core
local function esx()
    core = core or exports.es_extended:getSharedObject()
    return core
end

local function get(source) return esx().GetPlayerFromId(source) end
local function name(account) return account == 'cash' and 'money' or account end

local function wrap(player)
    if not player then return end
    local job, state = player.job or player.getJob(), Player(player.source).state
    return {
        id = player.identifier,
        first = player.get('firstName') or player.getName(),
        last = player.get('lastName') or '',
        female = player.get('sex') == 'f',
        police = Bridge.isPolice(job.name),
        duty = job.onDuty ~= false,
        down = state.isDead == true or GetEntityHealth(GetPlayerPed(player.source)) <= 0,
        cuffed = state.isHandcuffed == true or state.isCuffed == true,
        stress = 0,
        job = job.name,
        grade = tonumber(job.grade) or 0,
    }
end

---@return table? player { id, first, last, female, police, duty, down, cuffed, stress }
function Bridge.player(source) return wrap(get(source)) end

---@return table<number, table> players by server id
function Bridge.players()
    local list = {}
    for _, source in ipairs(GetPlayers()) do
        source = tonumber(source)
        local player = get(source)
        if player then list[source] = wrap(player) end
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
    local entry = player and player.getAccount(name(account))
    return entry and entry.money or 0
end

function Bridge.pay(source, account, amount, reason)
    local player = get(source)
    if not player or Bridge.money(source, account) < amount then return false end
    if amount <= 0 then return true end
    if player.chargeAccount then return player.chargeAccount(name(account), amount, reason) == true end
    player.removeAccountMoney(name(account), amount, reason)
    return true
end

function Bridge.give(source, account, amount, reason)
    local player = get(source)
    if not player then return false end
    player.addAccountMoney(name(account), amount, reason)
    return true
end

-- Money of a character that may be offline. Never goes below zero
---@return boolean paid
function Bridge.charge(identifier, amount, reason)
    if amount <= 0 then return true end
    local player = esx().GetPlayerFromIdentifier(identifier)
    if player then return Bridge.pay(player.source, 'bank', amount, reason) end
    return MySQL.update.await("UPDATE users SET accounts = JSON_SET(accounts, '$.bank', CAST(JSON_EXTRACT(accounts, '$.bank') AS SIGNED) - ?) WHERE identifier = ? AND CAST(JSON_EXTRACT(accounts, '$.bank') AS SIGNED) >= ?", { amount, identifier, amount }) > 0
end

function Bridge.credit(identifier, amount, reason)
    if amount <= 0 then return true end
    local player = esx().GetPlayerFromIdentifier(identifier)
    if player then return Bridge.give(player.source, 'bank', amount, reason) end
    return MySQL.update.await("UPDATE users SET accounts = JSON_SET(accounts, '$.bank', CAST(COALESCE(JSON_EXTRACT(accounts, '$.bank'), 0) AS SIGNED) + ?) WHERE identifier = ? AND JSON_VALID(accounts)", { amount, identifier }) > 0
end

---@return number? source
function Bridge.source(identifier)
    local player = esx().GetPlayerFromIdentifier(identifier)
    return player and player.source
end

function Bridge.setMeta(source, key, value)
    local player = get(source)
    if not player or not player.setMeta then return end
    if value == nil then if player.getMeta(key) ~= nil then player.clearMeta(key) end return end
    player.setMeta(key, value)
end

function Bridge.getMeta(source, key)
    local player = get(source)
    return player and player.getMeta and player.getMeta(key)
end

-- Jobs of ESX are kept in the database
function Bridge.addJob(job, data)
    if esx().DoesJobExist and esx().DoesJobExist(job, 0) then return end
    MySQL.query.await('INSERT IGNORE INTO jobs (name, label) VALUES (?, ?)', { job, data.label })
    if MySQL.scalar.await('SELECT COUNT(*) FROM job_grades WHERE job_name = ?', { job }) == 0 then
        for level, grade in pairs(data.grades) do
            MySQL.insert.await('INSERT INTO job_grades (job_name, grade, name, label, salary, skin_male, skin_female) VALUES (?, ?, ?, ?, ?, ?, ?)',
                { job, level, grade.isboss and 'boss' or ('grade%d'):format(level), grade.name, grade.payment, '{}', '{}' })
        end
    end
    if esx().RefreshJobs then esx().RefreshJobs() end
end

function Bridge.setBucket(source, bucket) SetPlayerRoutingBucket(source, bucket) end

-- Takes stress away. Only does something when esx_status knows a status called stress
function Bridge.calm(source, amount) TriggerClientEvent('esx_status:remove', source, 'stress', amount * 10000) end

---@return number count, number[] sources police on duty
function Bridge.police()
    local list = {}
    for source, player in pairs(Bridge.players()) do if player.police and player.duty then list[#list + 1] = source end end
    return #list, list
end

function Bridge.onLoad(handler) AddEventHandler('esx:playerLoaded', function(source) handler(source) end) end

function Bridge.onUnload(handler)
    AddEventHandler('esx:playerLogout', function(source) handler(source) end)
end

-- ESX tells nobody when a character is deleted. The script cleans up when it starts
function Bridge.onDelete() end

-- Where the characters are kept: table and column
Bridge.people = { 'users', 'identifier' }
