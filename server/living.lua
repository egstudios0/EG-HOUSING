-- Daily life in a home: lights, inner doors, dirt, rubbish and deliveries.
local config = require 'shared.settings'
local catalog = require 'data.catalog'
local finishes = require 'data.finishes'
local homes, inside = Estate.homes, Estate.inside
local dirty = {}        -- homes whose state has to be written

local COLORS = { ['#f4b860'] = true, ['#fff1dc'] = true, ['#dfeaff'] = true, ['#ff5f8f'] = true, ['#8b7bff'] = true, ['#3fb6ff'] = true, ['#35c48d'] = true, ['#ff4d3d'] = true }
local PRESETS = {
    day = { level = 70, color = '#fff1dc' },
    film = { level = 15, color = '#f4b860', only = { living = { level = 25, color = '#8b7bff' } } },
    party = { level = 55, color = '#ff5f8f', only = { living = { level = 65, color = '#8b7bff' }, kitchen = { level = 55, color = '#3fb6ff' } } },
    sleep = { level = 5, color = '#ff4d3d', only = { living = false, kitchen = false, bath = false, store = false } },
}

-- ---- State: one row for every home ----

local function fresh(home)
    local lights = {}
    for i in ipairs(Estate.interiors[home.interior].rooms) do lights[i] = { on = true, level = config.light.level, color = '#f4b860' } end
    return { lights = lights, evening = false, leave = true, away = false, clean = 100, trash = 0, finish = {}, layouts = {}, guard = {}, events = {}, letters = {}, scores = {} }
end

function Estate.living(home)
    if not home.live then home.live = fresh(home) end
    return home.live
end

-- Called with the row of the database, also after the interior of a draft was changed
function Estate.loadLiving(home, text)
    local ok, data = pcall(json.decode, text)
    local live = fresh(home)
    if ok and type(data) == 'table' then
        for i in ipairs(live.lights) do
            local light = type(data.lights) == 'table' and data.lights[i]
            if type(light) == 'table' then live.lights[i] = { on = light.on == true, level = math.tointeger(light.level) or config.light.level, color = COLORS[light.color] and light.color or '#f4b860' } end
        end
        live.evening, live.leave, live.away = data.evening == true, data.leave == true, data.away == true
        live.clean, live.trash = tonumber(data.clean) or 100, tonumber(data.trash) or 0
        for _, key in ipairs({ 'guard', 'events', 'letters', 'scores', 'songs' }) do if type(data[key]) == 'table' then live[key] = data[key] end end
        for _, key in ipairs({ 'armed', 'insured', 'climate', 'claim', 'blinds' }) do live[key] = data[key] == true end
        live.robbed, live.chime, live.stolen = tonumber(data.robbed), math.tointeger(data.chime), type(data.stolen) == 'table' and data.stolen or nil
        for from, to in pairs(type(data.finish) == 'table' and data.finish or {}) do if finishes.fits(home.interior, from, to) then live.finish[from] = to end end
        for _, layout in ipairs(type(data.layouts) == 'table' and data.layouts or {}) do
            if type(layout.name) == 'string' and type(layout.at) == 'table' then live.layouts[#live.layouts + 1] = { name = layout.name, at = layout.at } end
        end
    end
    home.live = live
end

local function touch(home) if home.id > 0 then dirty[home.id] = true end end
Estate.touch = touch

local function write()
    for id in pairs(dirty) do
        dirty[id] = nil
        if homes[id] then MySQL.prepare('INSERT INTO eg_housing_state (home, data) VALUES (?, ?) ON DUPLICATE KEY UPDATE data = VALUES(data)', { id, json.encode(homes[id].live) }) end
    end
end

local function tell(home, name, ...) for _, source in ipairs(Estate.people(home.id)) do TriggerClientEvent(name, source, home.id, ...) end end

---@return table what the players inside need to draw the home
function Estate.scene(home)
    local live = Estate.living(home)
    home.open = home.open or {}
    return { lights = live.lights, evening = live.evening, away = live.away, spots = Estate.spots(home), trash = live.trash >= config.dirt.bag, open = home.open, finish = live.finish, music = Estate.music(home), blinds = live.blinds == true }
end

-- ---- Lights ----

local function lodger(source, id)
    local home, player = homes[math.tointeger(tonumber(id))], Bridge.player(source)
    if home and home.status == 'live' and player and Estate.role(home, player.id) then return home, player end
end

local function shine(home)
    local live = Estate.living(home)
    touch(home)
    tell(home, 'eg-housing:lights', live.lights, live.evening, live.away)
end

---@param room number | 'all'
lib.callback.register('eg-housing:light', function(source, id, room, data)
    local home = lodger(source, id)
    if not home or type(data) ~= 'table' or Estate.fast(source, 'light', 60) then return {} end
    local live = Estate.living(home)
    local level = data.level ~= nil and math.tointeger(math.floor(tonumber(data.level) or 0)) or nil
    if data.level ~= nil and not level or level and (level < 5 or level > 100) or data.color ~= nil and not COLORS[data.color] then return {} end
    for i, light in ipairs(live.lights) do
        if room == 'all' or room == i then
            if data.on ~= nil then light.on = data.on == true end
            light.level, light.color = level or light.level, data.color or light.color
        end
    end
    live.away = false
    shine(home)
    return { ok = true }
end)

lib.callback.register('eg-housing:lightPreset', function(source, id, name)
    local home, preset = lodger(source, id), PRESETS[name]
    if not home or not preset or Estate.fast(source, 'light', 60) then return {} end
    local live, rooms = Estate.living(home), Estate.interiors[home.interior].rooms
    for i, light in ipairs(live.lights) do
        local own = preset.only and preset.only[rooms[i][5]]
        if own == nil then own = preset end
        light.on = own ~= false
        if own then light.level, light.color = own.level, own.color end
    end
    live.away = false
    shine(home)
    return { ok = true, lights = live.lights }
end)

lib.callback.register('eg-housing:lightAuto', function(source, id, key, on)
    local home = lodger(source, id)
    if not home or key ~= 'evening' and key ~= 'leave' then return {} end
    Estate.living(home)[key] = on == true
    shine(home)
    return { ok = true }
end)

-- ---- Inner doors ----

lib.callback.register('eg-housing:door', function(source, index)
    local place = inside[source]
    local home = place and homes[place.id]
    index = math.tointeger(index)
    if not home or not index or not Estate.interiors[home.interior].doors[index] or Estate.fast(source, 'door', 250) then return end
    home.open = home.open or {}
    home.open[index] = not home.open[index]
    tell(home, 'eg-housing:door', index, home.open[index])
    return true
end)

-- ---- Dirt and rubbish ----

-- Litter lies in the same places for everyone. Every piece is worth the same part of the cleanliness
function Estate.spots(home) return math.min(config.dirt.pieces, math.floor((100 - Estate.living(home).clean) * config.dirt.pieces / 100)) end

lib.callback.register('eg-housing:sweep', function(source)
    local place = inside[source]
    local home = place and not place.visit and not place.watch and homes[place.id]
    if not home or Estate.fast(source, 'sweep', config.dirt.time - 500) then return { message = locale('error.retry') } end
    local before = Estate.spots(home)
    if before == 0 then return {} end
    local live = Estate.living(home)
    live.clean = math.min(100, live.clean + 100 / config.dirt.pieces)
    if Estate.spots(home) == 0 then live.clean = 100 end
    touch(home)
    tell(home, 'eg-housing:dirt', Estate.spots(home), live.trash >= config.dirt.bag)
    return { ok = true, message = Estate.spots(home) == 0 and locale('dirt.done') or nil }
end)

-- The bag is gone when the person who took it goes out of the door
lib.callback.register('eg-housing:bag', function(source)
    local place = inside[source]
    local home = place and not place.visit and not place.watch and homes[place.id]
    if not home or Estate.living(home).trash < config.dirt.bag or home.bag and inside[home.bag] and inside[home.bag].bag then return { message = locale('dirt.no_bag') } end
    home.bag, place.bag = source, true
    tell(home, 'eg-housing:dirt', Estate.spots(home), false)
    return { ok = true, message = locale('dirt.take_out') }
end)

AddEventHandler('eg-housing:left', function(source, id, place)
    local home = homes[id]
    if not home or id < 0 then return end
    local live = Estate.living(home)
    if place and place.bag then
        live.trash, home.bag = 0, nil
        touch(home)
        Estate.toast(source, locale('dirt.out'), true)
    end
    if live.leave and not live.away and #Estate.people(id) == 0 then live.away = true touch(home) end
end)
AddEventHandler('eg-housing:entered', function(_, id)
    local home = homes[id]
    if home and id > 0 and Estate.living(home).away then
        home.live.away = false
        touch(home)
    end
end)

CreateThread(function()
    while true do
        Wait(600000)
        for id, home in pairs(homes) do
            local living = 0
            for _, source in ipairs(id > 0 and Estate.people(id) or {}) do if not inside[source].visit and not inside[source].watch then living = living + 1 end end
            if living > 0 then
                local live = Estate.living(home)
                local much = math.min(2, living)
                live.clean, live.trash = math.max(0, live.clean - config.dirt.speed / 6 * much), math.min(100, live.trash + config.dirt.rubbish / 6 * much)
                touch(home)
                tell(home, 'eg-housing:dirt', Estate.spots(home), live.trash >= config.dirt.bag and not home.bag)
            end
        end
    end
end)
CreateThread(function() while true do Wait(20000) write() end end)
AddEventHandler('onResourceStop', function(resource) if resource == cache.resource then write() end end)

-- ---- Deliveries ----

---@return number what it costs on top to have it right now
function Estate.express(price) return math.min(config.delivery.most, math.floor(price * config.delivery.part + 0.5)) end

local function parcels(home)
    local waiting, there, nextAt = 0, 0, nil
    for _, order in pairs(home.orders or {}) do
        if order.due <= os.time() then there = there + 1 else waiting = waiting + 1 nextAt = math.min(nextAt or order.due, order.due) end
    end
    return there, waiting, nextAt
end
Estate.parcels = parcels

function Estate.orderCount(home)
    local count = 0
    for _ in pairs(home.orders or {}) do count = count + 1 end
    return count
end

lib.callback.register('eg-housing:order', function(source, id, model)
    local home, player = lodger(source, id)
    local item = type(model) == 'string' and catalog.items[model]
    if item and item.off then item = nil end
    if not home or not item or not Estate.can(home, player.id, 'furnish') or Estate.fast(source, 'item', 250) then return { message = locale('error.not_yours') } end
    return Estate.lock({ 'home' .. home.id, 'person' .. player.id }, function()
        local count = Estate.orderCount(home)
        for _ in pairs(home.items) do count = count + 1 end
        if count >= Estate.class(home).items then return { message = locale('item.limit', Estate.class(home).items) } end
        if not Bridge.pay(source, 'bank', item.price, 'estate-furniture') then return { message = locale('error.money') } end
        local due, owner = os.time() + config.delivery.minutes * 60, Estate.resident(home)
        local order = MySQL.insert.await('INSERT INTO eg_housing_orders (home, owner, model, paid, due) VALUES (?, ?, ?, ?, ?)', { home.id, owner, model, item.price, due })
        home.orders = home.orders or {}
        home.orders[order] = { model = model, paid = item.price, due = due, owner = owner }
        Bridge.statement(player.id, locale('bank.furniture'), item.price, item.label:sub(1, 1) == '@' and locale(item.label:sub(2)) or item.label, 'withdraw')
        return { ok = true, message = locale('delivery.ordered', config.delivery.minutes) }
    end)
end)

-- Parcels at the door become furniture in the home's storage
lib.callback.register('eg-housing:parcel', function(source, id)
    local home, player = lodger(source, id)
    if not home or not Estate.can(home, player.id, 'furnish') then return { message = locale('error.not_yours') } end
    if not Estate.atDoor(source, home) then return { message = locale('error.far') } end
    return Estate.lock({ 'home' .. home.id }, function()
        local count = 0
        for order, data in pairs(home.orders or {}) do
            if data.due <= os.time() then
                home.orders[order] = nil
                local now = os.time()
                local item = MySQL.insert.await('INSERT INTO eg_housing_items (home, owner, model, placed, paid, bought_at) VALUES (?, ?, ?, 0, ?, ?)', { home.id, data.owner, data.model, data.paid, now })
                MySQL.query.await('DELETE FROM eg_housing_orders WHERE id = ?', { order })
                home.items[item] = { id = item, owner = data.owner, model = data.model, x = 0, y = 0, z = 0, h = 0, placed = false, power = true, paid = data.paid, bought_at = now }
                count = count + 1
            end
        end
        if count == 0 then return { message = locale('delivery.nothing') } end
        home.told = nil
        Estate.changed(home, false)
        return { ok = true, message = locale('delivery.inside', count) }
    end)
end)

-- Somebody who moves out takes the orders along: they wait with the other things at the city storage
function Estate.keepOrders(home)
    for order, data in pairs(home.orders or {}) do
        MySQL.insert.await('INSERT INTO eg_housing_items (home, owner, model, placed, paid, bought_at, expires) VALUES (NULL, ?, ?, 0, ?, ?, ?)', { data.owner, data.model, data.paid, os.time(), os.time() + config.escrow.days * 86400 })
        MySQL.query.await('DELETE FROM eg_housing_orders WHERE id = ?', { order })
    end
    home.orders = {}
end

CreateThread(function()
    while true do
        Wait(30000)
        for _, home in pairs(homes) do
            local there = parcels(home)
            if there > 0 and home.told ~= there then
                home.told = there
                Estate.tell(Estate.resident(home), locale('delivery.arrived', home.label), true)
                Estate.changed(home, false)
            end
        end
    end
end)
