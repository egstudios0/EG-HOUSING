-- Security: alarm, sensor, camera, steel door, hidden compartment, insurance and burglaries.
local config = require 'shared.settings'
local catalog = require 'data.catalog'
local homes, inside = Estate.homes, Estate.inside
local rob = config.robbery
local picking = {}      -- [source] = { id, at, time }
local looting = {}      -- [source] = { item, at, time }

-- ---- What happened at the home, the last ten things ----

---@param text? string something the camera saw
function Estate.event(home, kind, text)
    local live = Estate.living(home)
    table.insert(live.events, 1, { at = os.time(), kind = kind, text = text })
    live.events[11] = nil
    Estate.touch(home)
end

local function has(home, key) return Estate.living(home).guard[key] == true end

local function alarm(home, reason)
    Bridge.dispatch(locale('rob.dispatch', home.label), vec3(home.door.x, home.door.y, home.door.z))
    Estate.tell(Estate.resident(home), locale(reason, home.label))
end

-- The camera tells who it was, as far as it can be seen
local function look(source)
    local player = Bridge.player(source)
    local ped = GetPlayerPed(source)
    local masked = ped ~= 0 and GetPedDrawableVariation(ped, 1) > 0
    return locale(player and player.female and 'rob.woman' or 'rob.man') .. ', ' .. locale(masked and 'rob.masked' or 'rob.no_mask')
end

-- ---- Upgrades ----

lib.callback.register('eg-housing:guardBuy', function(source, id, key)
    local home, player = Estate.byResident(source, id)
    local item = type(key) == 'string' and config.guard[key]
    if not home or not item or home.starter or Estate.fast(source, 'guard', 500) then return { message = locale('error.not_yours') } end
    if has(home, key) then return { message = locale('guard.has') } end
    return Estate.lock({ 'home' .. home.id, 'person' .. player.id }, function()
        if not Bridge.pay(source, 'bank', item, 'estate-security') then return { message = locale('error.money') } end
        Bridge.statement(player.id, locale('guard.' .. key), item, home.label, 'withdraw')
        local live = Estate.living(home)
        live.guard[key] = true
        if key == 'alarm' then live.armed = true end
        Estate.touch(home)
        Estate.log(home.id, player.id, 'guard', item, key)
        return { ok = true, message = locale('guard.done') }
    end)
end)

lib.callback.register('eg-housing:guardArm', function(source, id, on)
    local home, player = homes[math.tointeger(tonumber(id))], Bridge.player(source)
    if not home or not player or not Estate.role(home, player.id) or not has(home, 'alarm') then return { message = locale('error.not_yours') } end
    Estate.living(home).armed = on == true
    Estate.touch(home)
    return { ok = true, message = locale(on and 'guard.armed' or 'guard.off') }
end)

lib.callback.register('eg-housing:insure', function(source, id, on)
    local home = Estate.byResident(source, id)
    if not home or home.starter then return { message = locale('error.not_yours') } end
    Estate.living(home).insured = on == true
    Estate.touch(home)
    return { ok = true }
end)

-- New locks: every key that was given away stops working
lib.callback.register('eg-housing:locks', function(source, id)
    local home, player = Estate.byResident(source, id)
    if not home or not next(home.keys) then return { message = locale('guard.no_keys') } end
    if not Bridge.pay(source, 'bank', config.locks, 'estate-locks') then return { message = locale('error.money') } end
    Bridge.statement(player.id, locale('guard.locks'), config.locks, home.label, 'withdraw')
    for citizenid in pairs(home.keys) do Estate.tell(citizenid, locale('key.lost', home.label)) end
    home.keys = {}
    MySQL.query('DELETE FROM eg_housing_keys WHERE home = ?', { home.id })
    Estate.changed(home, false)
    return { ok = true, message = locale('guard.new_locks') }
end)

-- ---- Watching the camera from anywhere ----

lib.callback.register('eg-housing:watch', function(source, id)
    local home, player = homes[math.tointeger(tonumber(id))], Bridge.player(source)
    if not home or not player or not Estate.role(home, player.id) or not has(home, 'camera') or inside[source] or GetPlayerRoutingBucket(source) ~= 0 then return { message = locale('guard.no_camera') } end
    if not Estate.powered(home) then return { message = locale('guard.no_power') } end
    return Estate.enter(source, home, { watch = true })
end)

-- ---- Breaking in ----

lib.callback.register('eg-housing:robStart', function(source, id)
    local home, player = homes[math.tointeger(tonumber(id))], Bridge.player(source)
    if not home or not player or home.starter or home.status ~= 'live' or not Estate.resident(home) or Estate.role(home, player.id) or inside[source] or Estate.sealed(home) then return { message = locale('error.retry') } end
    if Bridge.unable(source) or not Estate.atDoor(source, home) then return { message = locale('error.far') } end
    if player.police and player.duty then return { message = locale('error.retry') } end
    if not home.locked or home.broken then return { message = locale('rob.open') } end
    if Bridge.police() < rob.police then return { message = locale('rob.no_police') } end
    local live = Estate.living(home)
    if os.time() - (live.robbed or 0) < rob.days * 86400 then return { message = locale('rob.again') } end
    if home.picked and GetGameTimer() - home.picked < 60000 then return { message = locale('error.busy') } end
    if Inventory.count(source, rob.tool) < 1 then return { message = locale('rob.tool') } end
    local time = rob.time * (has(home, 'steel') and 2 or 1)
    home.picked = GetGameTimer()
    picking[source] = { id = home.id, at = GetGameTimer(), time = time }
    if has(home, 'camera') then Estate.event(home, 'camera_door', look(source)) end
    if has(home, 'alarm') and live.armed and Estate.powered(home) then
        alarm(home, 'rob.alarm')
        Estate.event(home, 'alarm')
        TriggerClientEvent('eg-housing:siren', -1, home.id, rob.siren)
    end
    return { ok = true, time = time, rounds = has(home, 'steel') and 5 or 3 }
end)

lib.callback.register('eg-housing:robDone', function(source, won)
    local try = picking[source]
    picking[source] = nil
    local home = try and homes[try.id]
    if not home then return { message = locale('error.retry') } end
    home.picked = nil
    if not won then
        if math.random() < rob.breaks then
            Inventory.remove(source, rob.tool, 1)
            return { message = locale('rob.tool_broke') }
        end
        return { message = locale('rob.slipped') }
    end
    if GetGameTimer() - try.at < try.time - 500 or not Estate.atDoor(source, home) or not Estate.resident(home) then return { message = locale('error.retry') } end
    local live = Estate.living(home)
    if os.time() - (live.robbed or 0) < rob.days * 86400 then return { message = locale('rob.again') } end
    live.robbed, live.stolen, live.claim = os.time(), {}, live.insured == true
    home.pried, home.searched, home.kinds = GetGameTimer() + rob.stay * 1000, {}, 0
    Estate.event(home, 'break_in', has(home, 'camera') and look(source) or nil)
    Estate.log(home.id, Bridge.player(source).id, 'robbery')
    Estate.changed(home)
    if math.random() < rob.witness then Bridge.dispatch(locale('rob.dispatch', home.label), vec3(home.door.x, home.door.y, home.door.z)) end
    if has(home, 'sensor') and Estate.powered(home) then
        SetTimeout(rob.sensor * 1000, function()
            if homes[home.id] ~= home then return end
            Estate.event(home, 'sensor')
            alarm(home, 'rob.moving')
        end)
    end
    return Estate.enter(source, home, { thief = true })
end)

---@return boolean the door is still open after a burglary
function Estate.pried(home) return home.pried ~= nil and GetGameTimer() < home.pried end

CreateThread(function()
    while true do
        Wait(3000)
        for source, place in pairs(inside) do
            local home = place.thief and homes[place.id]
            if home and not Estate.pried(home) then
                Estate.leave(source)
                Estate.toast(source, locale('rob.over'))
                Estate.changed(home)
            end
        end
    end
end)

-- ---- What a burglar takes ----

lib.callback.register('eg-housing:lootStart', function(source, id)
    local place = inside[source]
    local home = place and place.thief and homes[place.id]
    local item = home and home.items[math.tointeger(tonumber(id))]
    local use = item and item.placed and not item.yard and catalog.items[item.model].use
    if use ~= 'storage' and use ~= 'safe' and use ~= 'wardrobe' then return { message = locale('error.retry') } end
    if home.kinds >= rob.kinds then return { message = locale('rob.enough') } end
    if home.searched[item.id] then return { message = locale('rob.searched') } end
    home.searched[item.id] = true
    local time = use == 'safe' and rob.safe or rob.search
    looting[source] = { item = item.id, id = home.id, at = GetGameTimer(), time = time, safe = use == 'safe' }
    if use == 'safe' then
        Estate.event(home, 'safe')
        alarm(home, 'rob.safe_noise')
    end
    return { ok = true, time = time }
end)

lib.callback.register('eg-housing:lootDone', function(source, done)
    local try, place = looting[source], inside[source]
    looting[source] = nil
    local home = try and place and place.id == try.id and place.thief and homes[place.id]
    if not home then return { message = locale('error.retry') } end
    if not done or GetGameTimer() - try.at < try.time - 500 then
        home.searched[try.item] = nil
        return { message = locale('rob.stopped') }
    end
    local stash = try.safe and Estate.openSafe(try.item) or Estate.openStash(home)
    local live, slots, got = Estate.living(home), {}, {}
    for _, item in ipairs(Inventory.items(stash)) do slots[#slots + 1] = item end
    -- One kind from a cupboard, everything the limit allows from a safe
    local most = try.safe and rob.kinds or 1
    while #slots > 0 and most > 0 and home.kinds < rob.kinds do
        local item = table.remove(slots, math.random(#slots))
        local count = math.min(rob.most, math.ceil(item.count / 2))
        if Inventory.canCarry(source, item.name, count, item.metadata) and Inventory.remove(stash, item.name, count, item.metadata, item.slot) then
            Inventory.add(source, item.name, count, item.metadata)
            home.kinds, most = home.kinds + 1, most - 1
            got[#got + 1] = ('%dx %s'):format(count, item.label or item.name)
            live.stolen[#live.stolen + 1] = got[#got]
        end
    end
    Estate.touch(home)
    if #got == 0 then return { message = locale('rob.nothing') } end
    return { ok = true, message = locale('rob.got', table.concat(got, ', ')) }
end)

-- The person who lives there finds out what is gone. The insurance pays a fixed sum for every kind
AddEventHandler('eg-housing:entered', function(source, id)
    local home, player = homes[id], Bridge.player(source)
    if not home or id < 0 or not player or not inside[source] or inside[source].watch then return end
    local live = Estate.living(home)
    if Estate.resident(home) ~= player.id or not live.stolen then return end
    if Estate.pried(home) and #live.stolen < rob.kinds then return end
    local list, claim = live.stolen, live.claim
    live.stolen, live.claim = nil, nil
    Estate.touch(home)
    if #list == 0 then return Estate.toast(source, locale('rob.found_none')) end
    Estate.toast(source, locale('rob.found', table.concat(list, ', ')))
    if claim then
        local sum = config.insurance.pays * #list
        Bridge.credit(player.id, sum, 'estate-insurance')
        Bridge.statement(player.id, locale('guard.insurance'), sum, home.label, 'deposit')
        Estate.toast(source, locale('rob.paid', Estate.money(sum)), true)
    end
end)

-- ---- The hidden compartment ----

function Estate.hideName(home) return 'estate_hide_' .. home.id end
local function openHide(source, home)
    Inventory.stash(Estate.hideName(home), locale('guard.hide'), config.hide.slots, config.hide.weight)
    inside[source].stash = Estate.hideName(home)
    return { ok = true, stash = Estate.hideName(home) }
end

lib.callback.register('eg-housing:hide', function(source)
    local place, player = inside[source], Bridge.player(source)
    local home = place and homes[place.id]
    if not home or not player or place.thief or place.visit or place.watch then return { message = locale('error.retry') } end
    if has(home, 'hide') and Estate.can(home, player.id, 'storage') then return openHide(source, home) end
    -- The police look for it once for every raid. They never learn whether there is one
    if player.police and player.duty and home.broken then
        home.probed = home.probed or {}
        if home.probed[player.id] then return { message = locale('guard.looked') } end
        home.probed[player.id] = true
        if has(home, 'hide') and math.random() < config.hide.find then
            Estate.event(home, 'hide')
            return openHide(source, home)
        end
        return { message = locale('guard.not_found') }
    end
    return { message = locale('error.not_yours') }
end)

AddEventHandler('playerDropped', function()
    local try = picking[source]
    if try and homes[try.id] then homes[try.id].picked = nil end
    picking[source], looting[source] = nil, nil
end)
