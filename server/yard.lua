-- Gardens: furniture on the lot of a home, seen by everyone who passes by.
local config = require 'shared.settings'
local catalog = require 'data.catalog'
local homes = Estate.homes

function Estate.yardItem(item) return { id = item.id, model = item.model, x = item.x, y = item.y, z = item.z, h = item.h, rx = item.rx, ry = item.ry, power = item.power } end

local function list(home)
    local items = {}
    home.out = {}
    for id, item in pairs(home.items) do
        if item.placed and item.yard then
            items[#items + 1] = Estate.yardItem(item)
            home.out[id] = true
        end
    end
    return items
end

-- The whole garden again, after somebody moved out
function Estate.yardSend(home) if next(home.out or {}) then TriggerClientEvent('eg-housing:yard', -1, home.id, list(home)) end end

lib.callback.register('eg-housing:yards', function()
    while not Estate.ready do Wait(100) end
    local all = {}
    for id, home in pairs(homes) do
        local items = home.status == 'live' and list(home) or {}
        if #items > 0 then all[#all + 1] = { id = id, items = items } end
    end
    return all
end)

-- Everything of the lot counts as close
local function close(source, home)
    if GetPlayerRoutingBucket(source) ~= 0 or #home.area < 3 then return false end
    local reach = 20.0
    for _, corner in ipairs(home.area) do reach = math.max(reach, math.sqrt((corner.x - home.door.x) ^ 2 + (corner.y - home.door.y) ^ 2) + 15.0) end
    return Estate.near(source, home.door, reach)
end

function Estate.yardOpen(source, home)
    local player = Bridge.player(source)
    return player ~= nil and home.status == 'live' and not Estate.inside[source] and not Estate.sealed(home) and Estate.can(home, player.id, 'furnish') and close(source, home)
end

---@return table? home whose garden holds the piece, when the player stands there
function Estate.yardOf(source, id)
    id = math.tointeger(tonumber(id))
    for _, home in pairs(homes) do
        local item = id and home.items[id]
        if item then return item.yard and close(source, home) and home or nil end
    end
end

lib.callback.register('eg-housing:yardOpen', function(source, id)
    local home = homes[math.tointeger(tonumber(id))]
    if not home or not Estate.yardOpen(source, home) then return { message = locale('yard.closed') } end
    return { ok = true, area = home.area, door = home.door }
end)

-- Positions are measured from the door
local function placeAt(home, data)
    if type(data) ~= 'table' then return end
    for _, key in ipairs({ 'x', 'y', 'z', 'h' }) do if not Estate.number(data[key]) then return end end
    if data.z < -10.0 or data.z > 12.0 or not Estate.contains(home.area, home.door.x + data.x, home.door.y + data.y) then return end
    -- Nobody gets walled in
    if data.x ^ 2 + data.y ^ 2 < 1.2 then return nil, locale('yard.door') end
    local function lean(value) return Estate.number(value) and (value + 540.0) % 360.0 - 180.0 or 0.0 end
    return { x = data.x, y = data.y, z = data.z, h = data.h % 360.0, rx = lean(data.rx), ry = lean(data.ry) }
end

-- A fire can be lit by everyone who stands beside it
lib.callback.register('eg-housing:fire', function(source, id)
    local home = Estate.yardOf(source, id)
    local item = home and home.items[math.tointeger(tonumber(id))]
    if not item or catalog.items[item.model].use ~= 'fire' or Estate.fast(source, 'fire', 800) then return {} end
    item.power = not item.power
    MySQL.update('UPDATE eg_housing_items SET power = ? WHERE id = ?', { item.power and 1 or 0, item.id })
    Estate.show(home, item)
    return { ok = true }
end)

-- Buys a new piece for the garden, or puts one there that already belongs to the home
lib.callback.register('eg-housing:yardPut', function(source, id, model, itemId, data)
    local home, player = homes[math.tointeger(tonumber(id))], Bridge.player(source)
    if not home or not player or not Estate.yardOpen(source, home) or Estate.fast(source, 'item', 250) then return { message = locale('yard.closed') } end
    local item = itemId and home.items[math.tointeger(tonumber(itemId))]
    if itemId and not item then return { message = locale('error.retry') } end
    local kind = item and catalog.items[item.model] or not itemId and type(model) == 'string' and catalog.items[model]
    if not kind then return { message = locale('error.retry') } end
    if not catalog.outside(kind) then return { message = locale('yard.not_outside') } end
    local at, why = placeAt(home, data)
    if not at then return { message = why or locale('yard.outside') } end
    return Estate.lock({ 'home' .. home.id, 'person' .. player.id }, function()
        local there = 0
        for _, other in pairs(home.items) do if other.yard and other ~= item then there = there + 1 end end
        if there >= config.yard.items then return { message = locale('yard.limit', config.yard.items) } end
        if item then
            if home.items[item.id] ~= item then return { message = locale('error.retry') } end
            MySQL.update.await('UPDATE eg_housing_items SET x = ?, y = ?, z = ?, h = ?, rx = ?, ry = ?, placed = 1, yard = 1 WHERE id = ?', { at.x, at.y, at.z, at.h, at.rx, at.ry, item.id })
            for key, value in pairs(at) do item[key] = value end
            item.placed, item.yard = true, true
            Estate.show(home, item)
            return { ok = true, id = item.id, message = locale('item.moved') }
        end
        if Estate.count(home) + Estate.orderCount(home) >= Estate.class(home).items then return { message = locale('item.limit', Estate.class(home).items) } end
        local cost = kind.price + Estate.express(kind.price)
        if not Bridge.pay(source, 'bank', cost, 'estate-furniture') then return { message = locale('error.money') } end
        local now, owner = os.time(), Estate.resident(home)
        local new = MySQL.insert.await('INSERT INTO eg_housing_items (home, owner, model, x, y, z, h, rx, ry, yard, paid, bought_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?)', { home.id, owner, model, at.x, at.y, at.z, at.h, at.rx, at.ry, kind.price, now })
        home.items[new] = { id = new, owner = owner, model = model, x = at.x, y = at.y, z = at.z, h = at.h, rx = at.rx, ry = at.ry, placed = true, yard = true, power = true, paid = kind.price, bought_at = now }
        Bridge.statement(player.id, locale('bank.furniture'), cost, kind.label:sub(1, 1) == '@' and locale(kind.label:sub(2)) or kind.label, 'withdraw')
        Estate.show(home, home.items[new])
        return { ok = true, id = new, message = locale('item.bought') }
    end)
end)
