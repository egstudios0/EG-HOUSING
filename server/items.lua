-- Furniture and storage.
local config = require 'shared.settings'
local catalog = require 'data.catalog'
local homes, inside = Estate.homes, Estate.inside

if config.props then catalog.join(require 'data.props') end

-- id: a piece. Pieces in a garden can be reached from the street too
local function furnisher(source, id)
    local place, player = inside[source], Bridge.player(source)
    local home = place and homes[place.id] or not place and id and Estate.yardOf(source, id)
    if home and player and Estate.can(home, player.id, 'furnish') then return home, player end
end

function Estate.visible(home)
    local list = {}
    for id, item in pairs(home.items) do
        if item.placed and not item.yard then list[#list + 1] = { id = id, model = item.model, x = item.x, y = item.y, z = item.z, h = item.h, rx = item.rx, ry = item.ry, power = item.power, coded = item.code ~= nil } end
    end
    return list
end

local function show(home, item, id)
    -- A garden is seen by everyone
    local key = id or item.id
    local out = item and item.placed and item.yard
    home.out = home.out or {}
    if out or home.out[key] then
        home.out[key] = out or nil
        TriggerClientEvent('eg-housing:yardItem', -1, home.id, key, out and Estate.yardItem(item) or nil)
    end
    if out then item = nil end
    for _, source in ipairs(Estate.people(home.id)) do
        TriggerClientEvent('eg-housing:item', source, home.id, key, item and item.placed and { id = item.id, model = item.model, x = item.x, y = item.y, z = item.z, h = item.h, rx = item.rx, ry = item.ry, power = item.power, coded = item.code ~= nil } or nil)
    end
end

-- Positions are measured from the corner of the home, so they never depend on where it stands
local function placeAt(home, data)
    if type(data) ~= 'table' or not Estate.number(data.x) or not Estate.number(data.y) or not Estate.number(data.z) or not Estate.number(data.h) then return end
    local interior = Estate.interiors[home.interior]
    local b = interior.bounds
    if data.x < b[1] - 0.2 or data.y < b[2] - 0.2 or data.x > b[3] + 0.2 or data.y > b[4] + 0.2 or data.z < -0.2 or data.z > interior.height + 0.1 then return end
    -- rx and ry: how far the piece leans
    local function lean(value) return Estate.number(value) and (value + 540.0) % 360.0 - 180.0 or 0.0 end
    return { x = data.x, y = data.y, z = data.z, h = data.h % 360.0, rx = lean(data.rx), ry = lean(data.ry) }
end

Estate.show = show

local function count(home)
    local amount = 0
    for _ in pairs(home.items) do amount = amount + 1 end
    return amount
end
Estate.count = count

lib.callback.register('eg-housing:itemBuy', function(source, model, data)
    local home, player = furnisher(source)
    local item = type(model) == 'string' and catalog.items[model]
    if item and item.off then item = nil end
    if not home or not item or Estate.fast(source, 'item', 250) then return { message = locale('error.not_yours') } end
    local at = placeAt(home, data)
    if not at then return { message = locale('place.outside') } end
    return Estate.lock({ 'home' .. home.id, 'person' .. player.id }, function()
        if count(home) + Estate.orderCount(home) >= Estate.class(home).items then return { message = locale('item.limit', Estate.class(home).items) } end
        local cost = item.price + Estate.express(item.price)
        if not Bridge.pay(source, 'bank', cost, 'estate-furniture') then return { message = locale('error.money') } end
        local now = os.time()
        -- The furniture belongs to the person who lives there, whoever pays for it
        local owner = Estate.resident(home)
        local id = MySQL.insert.await('INSERT INTO eg_housing_items (home, owner, model, x, y, z, h, rx, ry, paid, bought_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', { home.id, owner, model, at.x, at.y, at.z, at.h, at.rx, at.ry, item.price, now })
        home.items[id] = { id = id, owner = owner, model = model, x = at.x, y = at.y, z = at.z, h = at.h, rx = at.rx, ry = at.ry, placed = true, power = true, paid = item.price, bought_at = now }
        Bridge.statement(player.id, locale('bank.furniture'), cost, item.label:sub(1, 1) == '@' and locale(item.label:sub(2)) or item.label, 'withdraw')
        show(home, home.items[id])
        return { ok = true, id = id, message = locale('item.bought') }
    end)
end)

-- Moves an item, or takes it out of the home's storage
lib.callback.register('eg-housing:itemMove', function(source, id, data)
    local home = furnisher(source)
    local item = home and home.items[math.tointeger(tonumber(id))]
    if not item or Estate.fast(source, 'item', 250) then return { message = locale('error.retry') } end
    local at = placeAt(home, data)
    if not at then return { message = locale('place.outside') } end
    item.x, item.y, item.z, item.h, item.rx, item.ry, item.placed = at.x, at.y, at.z, at.h, at.rx, at.ry, true
    item.yard = nil
    MySQL.update.await('UPDATE eg_housing_items SET x = ?, y = ?, z = ?, h = ?, rx = ?, ry = ?, placed = 1, yard = 0 WHERE id = ?', { at.x, at.y, at.z, at.h, at.rx, at.ry, item.id })
    show(home, item)
    return { ok = true, id = item.id, message = locale('item.moved') }
end)

local function emptySafe(item) return not item.code or #Inventory.items('estate_safe_' .. item.id) == 0 end

lib.callback.register('eg-housing:itemStore', function(source, id)
    local home = furnisher(source, id)
    local item = home and home.items[math.tointeger(tonumber(id))]
    if not item or not item.placed then return { message = locale('error.retry') } end
    if not emptySafe(item) then return { message = locale('safe.not_empty') } end
    item.placed, item.yard = false, nil
    MySQL.update('UPDATE eg_housing_items SET placed = 0, yard = 0 WHERE id = ?', { item.id })
    show(home, nil, item.id)
    return { ok = true, message = locale('item.stored') }
end)

-- Puts every piece where a saved layout wants it. at: [id] = place. Pieces without a place go to the storage
function Estate.arrange(home, at, only)
    local moved, stored = {}, {}
    for id, item in pairs(home.items) do
        local to = at[id]
        if to then
            item.x, item.y, item.z, item.h, item.rx, item.ry, item.placed = to.x, to.y, to.z, to.h, to.rx, to.ry, true
            item.yard = nil
            moved[#moved + 1] = { to.x, to.y, to.z, to.h, to.rx, to.ry, id }
            show(home, item)
        elseif not only and item.placed and not item.yard and emptySafe(item) then
            item.placed = false
            stored[#stored + 1] = { id }
            show(home, nil, id)
        end
    end
    if #moved > 0 then MySQL.prepare.await('UPDATE eg_housing_items SET x = ?, y = ?, z = ?, h = ?, rx = ?, ry = ?, placed = 1, yard = 0 WHERE id = ?', moved) end
    if #stored > 0 then MySQL.prepare.await('UPDATE eg_housing_items SET placed = 0 WHERE id = ?', stored) end
end

-- Several pieces at once: { { id, x, y, z, h, rx, ry }, ... }. All of them or none
lib.callback.register('eg-housing:itemsMove', function(source, list)
    local home = furnisher(source)
    if not home or type(list) ~= 'table' or #list == 0 or #list > 60 or Estate.fast(source, 'item', 250) then return { message = locale('error.retry') } end
    local to = {}
    for _, row in ipairs(list) do
        local item = type(row) == 'table' and home.items[math.tointeger(tonumber(row.id))]
        local at = item and item.placed and not item.yard and placeAt(home, row)
        if not at then return { message = locale('place.outside') } end
        to[item.id] = at
    end
    return Estate.lock({ 'home' .. home.id }, function()
        Estate.arrange(home, to, true)
        return { ok = true, message = locale('item.moved') }
    end)
end)

-- A room set. places: one for every piece, in the order of the catalogue
lib.callback.register('eg-housing:setBuy', function(source, name, places)
    local home, player = furnisher(source)
    local set = type(name) == 'string' and catalog.set(name)
    if not home or not set or type(places) ~= 'table' or #places ~= #set or Estate.fast(source, 'item', 250) then return { message = locale('error.retry') } end
    local spots, cost = {}, 0
    for i, piece in ipairs(set) do
        spots[i] = placeAt(home, places[i])
        if not spots[i] then return { message = locale('place.outside') } end
        cost = cost + catalog.price(piece[1], config.sets)
    end
    return Estate.lock({ 'home' .. home.id, 'person' .. player.id }, function()
        if count(home) + Estate.orderCount(home) + #set > Estate.class(home).items then return { message = locale('item.limit', Estate.class(home).items) } end
        if not Bridge.pay(source, 'bank', cost, 'estate-furniture') then return { message = locale('error.money') } end
        local now, owner, ids = os.time(), Estate.resident(home), {}
        for i, piece in ipairs(set) do
            local at, paid = spots[i], catalog.price(piece[1], config.sets)
            local id = MySQL.insert.await('INSERT INTO eg_housing_items (home, owner, model, x, y, z, h, rx, ry, paid, bought_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', { home.id, owner, piece[1], at.x, at.y, at.z, at.h, at.rx, at.ry, paid, now })
            home.items[id] = { id = id, owner = owner, model = piece[1], x = at.x, y = at.y, z = at.z, h = at.h, rx = at.rx, ry = at.ry, placed = true, power = true, paid = paid, bought_at = now }
            ids[i] = id
            show(home, home.items[id])
        end
        Bridge.statement(player.id, locale('bank.furniture'), cost, locale('set.' .. name), 'withdraw')
        return { ok = true, ids = ids, message = locale('set.bought') }
    end)
end)

lib.callback.register('eg-housing:itemSell', function(source, id)
    local home, player = furnisher(source, id)
    local item = home and home.items[math.tointeger(tonumber(id))]
    local role = home and Estate.role(home, player.id)
    if not item or (role ~= 'owner' and role ~= 'tenant') then return { message = locale('item.owner_only') } end
    return Estate.lock({ 'home' .. home.id }, function()
        if not home.items[item.id] then return { message = locale('error.retry') } end
        if not emptySafe(item) then return { message = locale('safe.not_empty') } end
        local fresh = os.time() - item.bought_at < config.refund.minutes * 60
        local back = math.floor(item.paid * (fresh and 1 or config.refund.late))
        home.items[item.id] = nil
        MySQL.query.await('DELETE FROM eg_housing_items WHERE id = ?', { item.id })
        if back > 0 then
            Bridge.give(source, 'bank', back, 'estate-furniture')
            Bridge.statement(player.id, locale('bank.refund'), back, home.label, 'deposit')
        end
        show(home, nil, item.id)
        return { ok = true, message = locale('item.sold', Estate.money(back)) }
    end)
end)

-- Lamps and televisions: everyone inside sees the same
lib.callback.register('eg-housing:itemPower', function(source, id)
    local place, player = inside[source], Bridge.player(source)
    local home = place and homes[place.id]
    local item = home and home.items[math.tointeger(tonumber(id))]
    if not item or place.visit or place.watch or not player or Estate.fast(source, 'power', 300) then return end
    item.power = not item.power
    MySQL.update('UPDATE eg_housing_items SET power = ? WHERE id = ?', { item.power and 1 or 0, item.id })
    show(home, item)
    return { ok = true }
end)

-- ---- Storage ----

local function stashOf(home) return 'estate_' .. home.id end

local function register(home)
    local class = Estate.class(home)
    Inventory.stash(stashOf(home), locale('storage.label', home.label), class.slots, class.weight)
end

Estate.openStash = function(home) register(home) return stashOf(home) end
function Estate.openSafe(id)
    local more = false
    for _, home in pairs(homes) do if home.items[id] then more = home.live ~= nil and home.live.guard.store == true end end
    Inventory.stash('estate_safe_' .. id, locale('safe.label'), more and 30 or 20, more and 45000 or 30000)
    return 'estate_safe_' .. id
end

local tries = {}
lib.callback.register('eg-housing:stash', function(source, id, code)
    local place, player = inside[source], Bridge.player(source)
    local home = place and homes[place.id]
    local item = home and home.items[math.tointeger(tonumber(id))]
    local data = item and item.placed and catalog.items[item.model]
    if not data or not player or place.visit or place.thief or place.watch then return { message = locale('error.retry') } end
    if data.use == 'safe' then
        if not item.code then
            if not Estate.can(home, player.id, 'storage') then return { message = locale('storage.no') } end
            if type(code) ~= 'string' or not code:match('^%d%d%d%d$') then return { ask = 'new' } end
            item.code = tostring(GetHashKey(('%d:%s:la'):format(item.id, code)))
            MySQL.update.await('UPDATE eg_housing_items SET code = ? WHERE id = ?', { item.code, item.id })
        else
            if type(code) ~= 'string' then return { ask = 'open' } end
            local mine = tries[source] or { count = 0, till = 0 }
            tries[source] = mine
            if GetGameTimer() < mine.till then return { message = locale('safe.wait') } end
            if tostring(GetHashKey(('%d:%s:la'):format(item.id, code))) ~= item.code then
                mine.count = mine.count + 1
                if mine.count >= 3 then mine.count, mine.till = 0, GetGameTimer() + 60000 end
                return { message = locale('safe.wrong') }
            end
            mine.count = 0
        end
        local name = Estate.openSafe(item.id)
        place.stash = name
        return { ok = true, stash = name }
    elseif data.use == 'storage' then
        -- The police can search a home they broke into
        if not Estate.can(home, player.id, 'storage') and not (player.police and home.broken) then return { message = locale('storage.no') } end
        register(home)
        place.stash = stashOf(home)
        return { ok = true, stash = place.stash }
    end
    return { message = locale('error.retry') }
end)

-- Nobody opens a stash the script did not allow a moment ago
Inventory.guard(function(source, stash)
    local place = inside[source]
    if place and place.stash == stash then return true end
    local waiting = Estate.collecting[source]
    return waiting ~= nil and waiting == stash
end)

-- ---- City storage: things of a lost home ----

Estate.collecting = {}

function Estate.keepStash(home, citizenid)
    register(home)
    local name = 'estate_escrow_' .. citizenid
    Inventory.stash(name, locale('escrow.label'), config.escrow.slots, config.escrow.weight)
    local all = { stashOf(home) }
    if Estate.living(home).guard.hide then
        all[2] = Estate.hideName(home)
        Inventory.stash(all[2], locale('guard.hide'), config.hide.slots, config.hide.weight)
    end
    for _, stash in ipairs(all) do
        for _, item in ipairs(Inventory.items(stash)) do
            if Inventory.add(name, item.name, item.count, item.metadata) then Inventory.remove(stash, item.name, item.count, item.metadata, item.slot) end
        end
    end
end

local function atEscrow(source)
    return GetPlayerRoutingBucket(source) == 0 and Estate.near(source, config.escrow.at, 5.0)
end

lib.callback.register('eg-housing:escrow', function(source)
    local player = Bridge.player(source)
    if not player or not atEscrow(source) then return { message = locale('error.far') } end
    local name = 'estate_escrow_' .. player.id
    Inventory.stash(name, locale('escrow.label'), config.escrow.slots, config.escrow.weight)
    Estate.collecting[source] = name
    return { ok = true, stash = name }
end)

-- Furniture that waits: any home of the person can take it
lib.callback.register('eg-housing:waiting', function(source)
    local player = Bridge.player(source)
    if not player then return {} end
    return MySQL.query.await('SELECT id, model, expires FROM eg_housing_items WHERE home IS NULL AND owner = ? AND expires > ?', { player.id, os.time() })
end)

lib.callback.register('eg-housing:collect', function(source, id)
    local home, player = Estate.byResident(source, math.tointeger(tonumber(id)))
    if not home then return { message = locale('error.not_yours') } end
    return Estate.lock({ 'home' .. home.id, 'person' .. player.id }, function()
        local room = Estate.class(home).items - count(home)
        local rows = MySQL.query.await('SELECT * FROM eg_housing_items WHERE home IS NULL AND owner = ? AND expires > ? ORDER BY id LIMIT ?', { player.id, os.time(), math.max(0, room) })
        if #rows == 0 then return { message = room <= 0 and locale('item.limit', Estate.class(home).items) or locale('escrow.none') } end
        for _, row in ipairs(rows) do
            MySQL.update.await('UPDATE eg_housing_items SET home = ?, placed = 0, expires = NULL WHERE id = ?', { home.id, row.id })
            row.home, row.placed = home.id, 0
            home.items[row.id] = Estate.item(row)
        end
        return { ok = true, message = locale('escrow.collected', #rows) }
    end)
end)

AddEventHandler('playerDropped', function() tries[source], Estate.collecting[source] = nil, nil end)
