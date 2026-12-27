-- Doors: going in and out, locks, the bell, keys, visits, the police and the first home of new characters.
local config = require 'shared.settings'
local homes, inside = Estate.homes, Estate.inside
local bells = {}        -- [home] = { [source] = time }
local invited = {}      -- [source] = { home, till }
local fights = {}       -- [source] = time of the last shot fired or taken
local warrants = {}     -- [home] = { till, officer }
local breaking = {}

local function stateOf(source) return Player(source).state end

-- Everyone in a home: list of sources
function Estate.people(id)
    local list = {}
    for source, place in pairs(inside) do if place.id == id then list[#list + 1] = source end end
    return list
end

local function visitor(place) return place and place.visit ~= nil end

-- ---- In and out ----

local function busyPlayer(source)
    local state = stateOf(source)
    if Bridge.unable(source) then return locale('door.unable') end
    if state.isCarrying or state.carrying or state.isEscorting or state.laCarry then return locale('door.carrying') end
    if fights[source] and GetGameTimer() - fights[source] < config.fight * 1000 then return locale('door.fight') end
end

function Estate.enter(source, home, extra)
    local player = Bridge.player(source)
    if not player then return { message = locale('error.retry') } end
    if inside[source] then Estate.leave(source, true) end
    inside[source] = { id = home.id, citizenid = player.id, visit = extra and extra.visit, watch = extra and extra.watch, thief = extra and extra.thief, since = GetGameTimer() }
    Bridge.setBucket(source, config.bucket + home.id)
    stateOf(source):set('inProperty', true, true)
    stateOf(source):set('laHome', home.label, true)
    if not visitor(inside[source]) and not inside[source].thief and not inside[source].watch then Bridge.setMeta(source, 'currentPropertyId', home.id) end
    TriggerEvent('eg-housing:entered', source, home.id, config.bucket + home.id)
    return {
        ok = true, id = home.id, label = home.label, interior = home.interior, spot = home.spot, door = home.door,
        items = Estate.visible(home), power = Estate.powered(home), scene = Estate.scene(home), visit = inside[source].visit, watch = inside[source].watch, thief = inside[source].thief, bucket = config.bucket + home.id,
    }
end

---@param quiet? boolean the client already knows
function Estate.leave(source, quiet)
    local place = inside[source]
    if not place then return end
    inside[source] = nil
    Bridge.setBucket(source, 0)
    stateOf(source):set('inProperty', false, true)
    stateOf(source):set('laHome', nil, true)
    Bridge.setMeta(source, 'currentPropertyId', nil)
    TriggerEvent('eg-housing:left', source, place.id, place)
    if not quiet then TriggerClientEvent('eg-housing:out', source) end
end

-- Everyone has to go: the home was sold, sealed or deleted
function Estate.empty(id, reason, keep)
    for _, source in ipairs(Estate.people(id)) do
        if not (keep and keep[inside[source].citizenid]) then
            Estate.leave(source)
            if reason then Estate.toast(source, reason) end
        end
    end
end

lib.callback.register('eg-housing:enter', function(source, id, mode)
    local home = homes[id]
    if not home or home.status ~= 'live' or inside[source] or Estate.fast(source, 'enter', 800) then return { message = locale('error.retry') } end
    if not Estate.atDoor(source, home) then return { message = locale('error.far') } end
    local reason = busyPlayer(source)
    if reason then return { message = reason } end
    local player = Bridge.player(source)

    local police = player.police and warrants[id] and home.broken
    if Estate.sealed(home) and not police then return { message = locale('door.sealed') } end
    local role = Estate.role(home, player.id)
    if role or police then return Estate.enter(source, home) end

    if mode == 'visit' then
        if not Estate.visitable(home) then return { message = locale('door.no_visit') } end
        return Estate.enter(source, home, { visit = config.visit * 60 })
    end
    local invite = invited[source]
    if invite and invite.home == id and GetGameTimer() < invite.till then
        invited[source] = nil
        return Estate.enter(source, home)
    end
    if Estate.pried(home) then return Estate.enter(source, home, { thief = true }) end
    if (not home.locked or home.broken or Estate.party(home)) and Estate.resident(home) then return Estate.enter(source, home) end
    return { message = locale('door.locked') }
end)

lib.callback.register('eg-housing:leave', function(source)
    local place = inside[source]
    local home = place and homes[place.id]
    Estate.leave(source, true)
    return { ok = true, door = home and home.door }
end)

-- Visits end on their own, and nobody stays in a room without being in it
CreateThread(function()
    while true do
        Wait(5000)
        for source, place in pairs(inside) do
            local home = homes[place.id]
            local ped = GetPlayerPed(source)
            if not home then
                Estate.leave(source)
            elseif place.visit and GetGameTimer() - place.since > place.visit * 1000 then
                Estate.leave(source)
                Estate.toast(source, locale('door.visit_over'))
            elseif not place.watch and GetGameTimer() - place.since > 20000 and ped ~= 0 and #(GetEntityCoords(ped) - vec3(home.spot.x, home.spot.y, home.spot.z)) > 90.0 then
                Estate.leave(source, true) -- moved away by another script
                TriggerClientEvent('eg-housing:out', source, true)
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    -- The home stays in the character's data, so it opens again at the next login
    inside[source], invited[source], fights[source] = nil, nil, nil
    for _, list in pairs(bells) do list[source] = nil end
end)
Bridge.onUnload(function(source)
    if not inside[source] then return end
    inside[source] = nil
    Bridge.setBucket(source, 0)
    TriggerClientEvent('eg-housing:out', source, true)
end)

-- The spawn menu of the framework asks for the last home with this event
local spawned = {}
Bridge.onLoad(function(source) spawned[source] = GetGameTimer() end)
local function wake(source, id)
    local home = id and homes[id]
    local player = Bridge.player(source)
    if not player or inside[source] then return end
    if spawned[source] and GetGameTimer() - spawned[source] > 60000 then return end
    spawned[source] = -60000
    local role = home and not Estate.sealed(home) and Estate.role(home, player.id)
    -- A guest or someone who lost the home wakes up in front of the door
    if Bridge.getMeta(source, 'currentPropertyId') ~= id and not role then return end
    if role then
        TriggerClientEvent('eg-housing:wake', source, Estate.enter(source, home))
    else
        Bridge.setMeta(source, 'currentPropertyId', nil)
        if home then TriggerClientEvent('eg-housing:wake', source, { door = home.door }) end
    end
end
if Bridge.asksForHome then
    RegisterNetEvent(Bridge.asksForHome, function(data)
        if type(data) == 'table' and data.isSpawn then wake(source, math.tointeger(tonumber(data.id))) end
    end)
else
    -- Other frameworks put the character back to the last position, which is under the map when he left the server at home
    Bridge.onLoad(function(source)
        SetTimeout(4000, function()
            local id = math.tointeger(tonumber(Bridge.getMeta(source, 'currentPropertyId')))
            local home, ped = id and homes[id], GetPlayerPed(source)
            if home and ped ~= 0 and #(GetEntityCoords(ped) - vec3(home.spot.x, home.spot.y, home.spot.z)) < 120.0 then wake(source, id) end
        end)
    end)
end

-- ---- Lock and bell ----

lib.callback.register('eg-housing:lock', function(source, id)
    local home = homes[id]
    local player = Bridge.player(source)
    if not home or not player or Estate.fast(source, 'lock') then return { message = locale('error.retry') } end
    if not Estate.role(home, player.id) then return { message = locale('error.not_yours') } end
    if not (inside[source] and inside[source].id == id) and not Estate.atDoor(source, home) then return { message = locale('error.far') } end
    if home.broken then return { message = locale('door.broken') } end
    home.locked = not home.locked
    MySQL.update('UPDATE eg_housing_homes SET locked = ? WHERE id = ?', { home.locked and 1 or 0, id })
    Estate.changed(home)
    return { ok = true, locked = home.locked, message = home.locked and locale('door.now_locked') or locale('door.now_open') }
end)

lib.callback.register('eg-housing:ring', function(source, id)
    local home = homes[id]
    if not home or not Estate.atDoor(source, home) or Estate.fast(source, 'ring', 6000) then return { message = locale('door.ring_wait') } end
    local player = Bridge.player(source)
    if not player then return {} end
    local people = Estate.people(id)
    bells[id] = bells[id] or {}
    bells[id][source] = GetGameTimer()
    home.rang = { at = os.time(), missed = #people == 0 }
    local name = locale('door.someone', source) -- the names people may see are the nametag script's business
    for _, target in ipairs(people) do TriggerClientEvent('eg-housing:bell', target, source, name, Estate.living(home).chime) end
    if #people == 0 then Estate.tell(Estate.resident(home), locale('door.missed_ring', home.label)) end
    return { ok = true, message = locale('door.rang') }
end)

lib.callback.register('eg-housing:let', function(source, target)
    local place = inside[source]
    local home = place and homes[place.id]
    local player = Bridge.player(source)
    target = math.tointeger(tonumber(target))
    local at = home and target and bells[home.id] and bells[home.id][target]
    if not at or not Estate.role(home, player.id) or GetGameTimer() - at > 120000 or not Estate.atDoor(target, home, 8.0) then return { message = locale('door.gone') } end
    bells[home.id][target] = nil
    invited[target] = { home = home.id, till = GetGameTimer() + 60000 }
    TriggerClientEvent('eg-housing:invited', target, home.id)
    return { ok = true, message = locale('door.let') }
end)

-- ---- Keys ----

local function resident(source, id)
    local home, player = homes[id], Bridge.player(source)
    local role = home and player and Estate.role(home, player.id)
    if role == 'owner' or role == 'tenant' then return home, player end
end
Estate.byResident = resident

lib.callback.register('eg-housing:keyGive', function(source, id, target)
    local home, player = resident(source, id)
    target = math.tointeger(tonumber(target))
    local other = target and Bridge.player(target)
    if not home or Estate.fast(source, 'key') then return { message = locale('error.not_yours') } end
    if not other or target == source or GetPlayerRoutingBucket(target) ~= GetPlayerRoutingBucket(source) or not Estate.near(target, GetEntityCoords(GetPlayerPed(source)), 6.0) then return { message = locale('key.nobody') } end
    if home.keys[other.id] then return { message = locale('key.already') } end
    local count = 0
    for _ in pairs(home.keys) do count = count + 1 end
    if count >= config.keys then return { message = locale('key.full', config.keys) } end
    local name = ('%s %s'):format(other.first or '', other.last or '')
    home.keys[other.id] = { name = name, storage = false, furnish = false, garage = false, share = 0 }
    MySQL.insert.await('INSERT INTO eg_housing_keys (home, citizenid, name) VALUES (?, ?, ?)', { id, other.id, name })
    Estate.log(id, player.id, 'key', 0, name)
    Estate.changed(home, false)
    Estate.toast(target, locale('key.got', home.label), true)
    return { ok = true, message = locale('key.given', name) }
end)

lib.callback.register('eg-housing:keySet', function(source, id, citizenid, right, value)
    local home = resident(source, id)
    local key = home and home.keys[citizenid]
    if not key or (right ~= 'storage' and right ~= 'furnish' and right ~= 'garage') then return { message = locale('error.retry') } end
    key[right] = value == true
    MySQL.update('UPDATE eg_housing_keys SET ' .. right .. ' = ? WHERE home = ? AND citizenid = ?', { key[right] and 1 or 0, id, citizenid })
    Estate.changed(home, false)
    return { ok = true }
end)

-- Part of the weekly power, water and internet a roommate pays
lib.callback.register('eg-housing:keyShare', function(source, id, citizenid, share)
    local home = resident(source, id)
    local key = home and home.keys[citizenid]
    local player = Bridge.player(source)
    share = math.tointeger(share)
    -- The roommate decides, the resident can only take it back
    if not key and homes[id] and player and player.id == citizenid then home, key = homes[id], homes[id].keys[citizenid] elseif share ~= 0 then return { message = locale('key.share_own') } end
    if not key or not share or (share ~= 0 and share ~= 25 and share ~= 50) then return { message = locale('error.retry') } end
    key.share = share
    MySQL.update('UPDATE eg_housing_keys SET share = ? WHERE home = ? AND citizenid = ?', { share, id, citizenid })
    return { ok = true }
end)

lib.callback.register('eg-housing:keyTake', function(source, id, citizenid)
    local home, player = resident(source, id)
    local self = Bridge.player(source)
    -- People can also give their own key back
    if not home and self and self.id == citizenid and homes[id] and homes[id].keys[citizenid] then home, player = homes[id], self end
    if not home or not home.keys[citizenid] then return { message = locale('error.retry') } end
    home.keys[citizenid] = nil
    MySQL.query('DELETE FROM eg_housing_keys WHERE home = ? AND citizenid = ?', { id, citizenid })
    Estate.changed(home, false)
    if player.id ~= citizenid then Estate.tell(citizenid, locale('key.lost', home.label)) end
    return { ok = true, message = locale('key.taken') }
end)

-- ---- Police ----

RegisterNetEvent('eg-housing:fight', function() fights[source] = GetGameTimer() end)
AddEventHandler('weaponDamageEvent', function(sender, data)
    local now = GetGameTimer()
    fights[tonumber(sender)] = now
    local net = data and (data.hitGlobalId or data.hitGlobalIds and data.hitGlobalIds[1])
    local entity = net and net ~= 0 and NetworkGetEntityFromNetworkId(net)
    local victim = entity and entity ~= 0 and IsPedAPlayer(entity) and NetworkGetEntityOwner(entity)
    if victim then fights[victim] = now end
end)

local function officers(home)
    local count = 0
    for source, player in pairs(Bridge.players()) do
        if player.police and player.duty and Estate.atDoor(source, home, 12.0) then count = count + 1 end
    end
    return count
end

lib.callback.register('eg-housing:warrant', function(source, id)
    local home, player = homes[id], Bridge.player(source)
    if not home or not player or not player.police or not player.duty then return { message = locale('police.only') } end
    if player.grade < config.police.warrant then return { message = locale('police.rank') } end
    if not Estate.atDoor(source, home, 12.0) then return { message = locale('error.far') } end
    if not Estate.resident(home) then return { message = locale('police.empty') } end
    warrants[id] = { till = os.time() + config.police.hours * 3600, officer = player.id }
    Estate.log(id, player.id, 'warrant')
    Bridge.tellPolice(function(target) Estate.toast(target, locale('police.signed', home.label), true) end)
    return { ok = true }
end)

lib.callback.register('eg-housing:breakStart', function(source, id)
    local home, player = homes[id], Bridge.player(source)
    if not home or not player or not player.police or not player.duty then return { message = locale('police.only') } end
    if not warrants[id] or warrants[id].till < os.time() then return { message = locale('police.no_warrant') } end
    if home.broken then return { message = locale('police.already') } end
    if not Estate.atDoor(source, home) then return { message = locale('error.far') } end
    if officers(home) < config.police.officers then return { message = locale('police.more', config.police.officers) } end
    breaking[source] = { id = id, at = GetGameTimer() }
    for _, target in ipairs(Estate.people(id)) do Estate.toast(target, locale('police.knock')) end
    return { ok = true, time = config.police.time }
end)

lib.callback.register('eg-housing:breakDone', function(source)
    local try = breaking[source]
    breaking[source] = nil
    local home = try and homes[try.id]
    if not home or GetGameTimer() - try.at < config.police.time - 500 or not Estate.atDoor(source, home) then return { message = locale('error.retry') } end
    home.broken, home.locked, home.probed = true, false, {}
    MySQL.update('UPDATE eg_housing_homes SET broken = 1, locked = 0 WHERE id = ?', { home.id })
    Estate.log(home.id, Bridge.player(source).id, 'raid')
    Estate.tell(Estate.resident(home), locale('police.raided', home.label))
    Estate.changed(home)
    return { ok = true, message = locale('police.broken') }
end)

lib.callback.register('eg-housing:repair', function(source, id)
    local home = resident(source, id)
    if not home or not home.broken then return { message = locale('error.retry') } end
    if not Bridge.pay(source, 'bank', config.police.repair, 'estate-repair') then return { message = locale('error.money') } end
    Bridge.statement(Bridge.player(source).id, locale('bank.repair'), config.police.repair, home.label, 'withdraw')
    home.broken, home.locked = false, true
    warrants[id] = nil
    MySQL.update('UPDATE eg_housing_homes SET broken = 0, locked = 1 WHERE id = ?', { id })
    Estate.changed(home)
    return { ok = true, message = locale('door.repaired') }
end)

-- Other scripts can ask: is there a valid warrant for this home
exports('hasWarrant', function(id) return warrants[id] ~= nil and warrants[id].till > os.time() end)
exports('getInside', function(source) return inside[source] and inside[source].id end)

-- ---- First home of a new character ----

local starting = {}
---@param quiet? boolean only give the home, the player stays where he is
lib.callback.register('eg-housing:starter', function(source, quiet)
    local player = Bridge.player(source)
    if not config.starter or not player or starting[player.id] or inside[source] then return end
    while not Estate.ready do Wait(100) end
    for _, home in pairs(homes) do if Estate.resident(home) == player.id or home.owner == player.id then return end end
    starting[player.id] = true
    local at, start = config.starter.at, os.time()
    local door = { x = at.x, y = at.y, z = at.z, h = at.w }
    local spot = { x = at.x, y = at.y, z = at.z - config.depth }
    local id = MySQL.insert.await('INSERT INTO eg_housing_homes (label, zone, interior, status, door, spot, garages, price, rent, starter) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 1)',
        { config.starter.label, 'STRAW', config.starter.interior, 'live', json.encode(door), json.encode(spot), '[]', 0, config.starter.rent })
    local label = ('%s %d'):format(config.starter.label, id)
    MySQL.update.await('UPDATE eg_housing_homes SET label = ? WHERE id = ?', { label, id })
    local free = start + config.starter.free * 86400
    MySQL.insert.await('INSERT INTO eg_housing_leases (home, tenant, weekly, since, free_until) VALUES (?, ?, ?, ?, ?)', { id, player.id, config.starter.rent, start, free })
    local home = Estate.add(MySQL.single.await('SELECT * FROM eg_housing_homes WHERE id = ?', { id }))
    home.lease = { tenant = player.id, weekly = config.starter.rent, deposit = 0, missed = 0, since = start, free_until = free }
    starting[player.id] = nil
    Estate.changed(home)
    if quiet then return { ok = true, label = home.label, door = home.door } end
    return Estate.enter(source, home)
end)
