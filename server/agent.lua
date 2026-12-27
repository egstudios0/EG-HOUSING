-- The agent's job: building homes, publishing, editing and deleting them.
local config = require 'shared.settings'
local homes = Estate.homes
local interiors = Estate.interiors

-- ---- Geometry of a lot ----

local function crossing(a, b, c, d)
    local function side(p, q, r) return (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x) end
    return side(a, b, c) * side(a, b, d) < 0 and side(c, d, a) * side(c, d, b) < 0
end

local function contains(area, x, y)
    local within, j = false, #area
    for i = 1, #area do
        local a, b = area[i], area[j]
        if (a.y > y) ~= (b.y > y) and x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x then within = not within end
        j = i
    end
    return within
end
Estate.contains = contains

local function size(area)
    local sum, j = 0.0, #area
    for i = 1, #area do sum = sum + (area[j].x * area[i].y - area[i].x * area[j].y) j = i end
    return math.abs(sum) / 2
end

local function gap(area, x, y)
    if contains(area, x, y) then return 0.0 end
    local best, j = math.huge, #area
    for i = 1, #area do
        local a, b = area[j], area[i]
        local dx, dy = b.x - a.x, b.y - a.y
        local length = dx * dx + dy * dy
        local t = length > 0 and math.max(0.0, math.min(1.0, ((x - a.x) * dx + (y - a.y) * dy) / length)) or 0.0
        best = math.min(best, math.sqrt((x - a.x - dx * t) ^ 2 + (y - a.y - dy * t) ^ 2))
        j = i
    end
    return best
end

local function overlap(a, b)
    if a[1].z and b[1].z and math.abs(a[1].z - b[1].z) > 25.0 then return false end
    if contains(a, b[1].x, b[1].y) or contains(b, a[1].x, a[1].y) then return true end
    for i = 1, #a do
        for j = 1, #b do
            if crossing(a[i], a[i % #a + 1], b[j], b[j % #b + 1]) then return true end
        end
    end
    return false
end
Estate.geometry = { contains = contains, size = size, gap = gap, overlap = overlap }

-- ---- Price ----

function Estate.price(interior, zone, garages)
    local home, price = interiors[interior], config.price
    local value = home.area * price.meter * (config.zones[zone] or config.zones.other) * price.class[home.class] + garages * price.garage
    return math.floor(value / price.round + 0.5) * price.round
end

local function point(value, turn)
    if type(value) ~= 'table' or not Estate.number(value.x) or not Estate.number(value.y) or not Estate.number(value.z) then return end
    if turn and not Estate.number(value.h) then return end
    return { x = math.floor(value.x * 100 + 0.5) / 100, y = math.floor(value.y * 100 + 0.5) / 100, z = math.floor(value.z * 100 + 0.5) / 100, h = turn and value.h % 360.0 or nil }
end

-- Everything the page and the building tool send is checked again here
---@return table? data, string? reason
local function check(source, data, ignore)
    if type(data) ~= 'table' then return nil, locale('error.retry') end
    local label = type(data.label) == 'string' and data.label:gsub('[%c<>]', ''):match('^%s*(.-)%s*$') or ''
    if #label < 4 or #label > 60 then return nil, locale('build.bad_label') end
    for id, home in pairs(homes) do if id ~= ignore and home.label:lower() == label:lower() then return nil, locale('build.same_label') end end

    local corners = {}
    if type(data.area) ~= 'table' or #data.area < config.corners.min or #data.area > config.corners.max then return nil, locale('build.bad_area') end
    for i, value in ipairs(data.area) do
        corners[i] = point(value)
        if not corners[i] then return nil, locale('build.bad_area') end
    end
    for i = 1, #corners do
        for j = i + 2, #corners do
            if not (i == 1 and j == #corners) and crossing(corners[i], corners[i % #corners + 1], corners[j], corners[j % #corners + 1]) then return nil, locale('build.crossed') end
        end
    end
    local meters = size(corners)
    if meters < config.size.min or meters > config.size.max then return nil, locale('build.bad_size', config.size.min, config.size.max) end

    local door = point(data.door, true)
    if not door or gap(corners, door.x, door.y) > 2.0 then return nil, locale('build.bad_door') end
    if not Estate.near(source, door, 150.0) then return nil, locale('error.far') end
    for _, place in ipairs(config.blocked) do
        if gap(corners, place.at.x, place.at.y) < place.radius and math.abs(door.z - place.at.z) < 60.0 then return nil, locale('build.blocked') end
    end
    for id, home in pairs(homes) do
        if id ~= ignore and #home.area > 2 and overlap(corners, home.area) then return nil, locale('build.overlap', home.label) end
    end

    local spots = {}
    if type(data.garages) == 'table' then
        if #data.garages > config.garages then return nil, locale('build.bad_garage') end
        for i, value in ipairs(data.garages) do
            spots[i] = point(value, true)
            if not spots[i] or gap(corners, spots[i].x, spots[i].y) > 12.0 then return nil, locale('build.bad_garage') end
        end
    end

    local interior = math.tointeger(tonumber(data.interior))
    if not interior or not interiors[interior] then return nil, locale('error.retry') end
    -- The dry place under the door, found by the agent's game. Never far from the door
    local spot = point(data.spot)
    if not spot or #(vec3(spot.x, spot.y, 0.0) - vec3(door.x, door.y, 0.0)) > 400.0 or spot.z > door.z - config.depth * 0.6 or spot.z < door.z - config.depth * 2.0 then return nil, locale('error.retry') end

    local zone = type(data.zone) == 'string' and data.zone:upper():match('^[%w_]+$') or 'other'
    zone = config.zones[zone] and zone or 'other'
    local base = Estate.price(interior, zone, #spots)
    local price = math.tointeger(tonumber(data.price)) or base
    local low, high = base * (1 - config.price.haggle) - 1, base * (1 + config.price.haggle) + 1
    if price < low or price > high then return nil, locale('build.bad_price') end
    local sale, lease = data.sale == true, data.lease == true
    if not sale and not lease then return nil, locale('build.no_offer') end
    return { label = label, area = corners, door = door, garages = spots, interior = interior, spot = Estate.spotOf(interior, spot), zone = zone, price = price, rent = math.floor(price * config.rent.rate + 0.5), sale = sale, lease = lease }
end

local function save(home)
    MySQL.update.await('UPDATE eg_housing_homes SET label = ?, zone = ?, interior = ?, status = ?, area = ?, door = ?, spot = ?, garages = ?, price = ?, rent = ?, for_sale = ?, for_rent = ? WHERE id = ?', {
        home.label, home.zone, home.interior, home.status, json.encode(home.area), json.encode(home.door), json.encode(home.spot), json.encode(home.garages), home.price, home.rent, home.for_sale and 1 or 0, home.for_rent and 1 or 0, home.id,
    })
end

local function publish(home)
    home.status = 'live'
    save(home)
    Estate.garage(home)
    Estate.changed(home)
end

lib.callback.register('eg-housing:quote', function(source, interior, zone, garages)
    if not Estate.agent(source, config.grade.build) or not interiors[interior] then return end
    zone = config.zones[zone] and zone or 'other'
    garages = math.max(0, math.min(config.garages, math.tointeger(garages) or 0))
    return { price = Estate.price(interior, zone, garages), zone = config.zones[zone], area = interiors[interior].area, class = interiors[interior].class }
end)

lib.callback.register('eg-housing:save', function(source, data, live)
    local agent = Estate.agent(source, config.grade.build)
    if not agent then return { message = locale('error.not_agent') } end
    return Estate.lock({ 'build' }, function()
        local id = type(data) == 'table' and math.tointeger(tonumber(data.id)) or nil
        local home = id and homes[id]
        if id and (not home or home.starter) then return { message = locale('error.retry') } end
        if home and (Estate.resident(home) or home.owner or home.auction) then return { message = locale('build.has_owner') } end
        if home and home.agent ~= agent.id and agent.grade < config.grade.publish then return { message = locale('error.not_agent') } end
        local good, reason = check(source, data, id)
        if not good then return { message = reason } end
        if live and agent.grade < config.grade.publish then live = false end

        if not home then
            id = MySQL.insert.await('INSERT INTO eg_housing_homes (label, zone, interior, status, area, door, spot, garages, price, rent, agent) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', {
                good.label, good.zone, good.interior, 'draft', json.encode(good.area), json.encode(good.door), json.encode(good.spot), json.encode(good.garages), good.price, good.rent, agent.id,
            })
            home = { id = id, status = 'draft', agent = agent.id, owned_at = 0, locked = true, broken = false, internet = true, missed = 0, starter = false, keys = {}, items = {}, orders = {} }
            homes[id] = home
        end
        for key, value in pairs({ label = good.label, area = good.area, door = good.door, garages = good.garages, interior = good.interior, spot = good.spot, zone = good.zone, price = good.price, rent = good.rent, for_sale = good.sale, for_rent = good.lease }) do home[key] = value end
        home.live, home.open = nil, nil
        Estate.empty(id)
        Estate.log(id, agent.id, live and 'publish' or 'draft', home.price, home.label)
        if live or home.status == 'live' then publish(home) else save(home) end
        return { ok = true, id = id, live = home.status == 'live', message = home.status == 'live' and locale('build.published') or locale('build.saved') }
    end)
end)

lib.callback.register('eg-housing:publish', function(source, id)
    local agent = Estate.agent(source, config.grade.publish)
    local home = homes[math.tointeger(tonumber(id))]
    if not agent then return { message = locale('error.not_agent') } end
    if not home or home.status ~= 'draft' then return { message = locale('error.retry') } end
    Estate.log(home.id, agent.id, 'publish', home.price, home.label)
    publish(home)
    return { ok = true, message = locale('build.published') }
end)

lib.callback.register('eg-housing:delete', function(source, id)
    local agent = Estate.agent(source, config.grade.build)
    local home = homes[math.tointeger(tonumber(id))]
    if not agent or not home or home.starter then return { message = locale('error.retry') } end
    if agent.grade < config.grade.publish and not (home.status == 'draft' and home.agent == agent.id) then return { message = locale('error.not_agent') } end
    if home.owner or home.lease or home.auction then return { message = locale('build.has_owner') } end
    if Bridge.parked(Estate.garageName(home)) > 0 then return { message = locale('build.cars_inside') } end
    Estate.empty(home.id, locale('door.deleted'))
    homes[home.id] = nil
    MySQL.query.await('DELETE FROM eg_housing_homes WHERE id = ?', { home.id })
    Estate.log(home.id, agent.id, 'delete', 0, home.label)
    Estate.removed(home.id)
    return { ok = true, message = locale('build.deleted') }
end)

-- The agent's list: drafts and homes, with the data the tool needs to open one again
lib.callback.register('eg-housing:agentList', function(source)
    local agent = Estate.agent(source, config.grade.sell)
    if not agent then return end
    local list = {}
    for id, home in pairs(homes) do
        if not home.starter and home.status ~= 'preview' and (home.status == 'live' or home.agent == agent.id or agent.grade >= config.grade.publish) then
            list[#list + 1] = {
                id = id, label = home.label, status = home.status, interior = home.interior, zone = home.zone, price = home.price, rent = home.rent, door = home.door, area = home.area, garages = home.garages,
                sale = home.for_sale, lease = home.for_rent, taken = home.owner ~= nil or home.lease ~= nil, mine = home.agent == agent.id,
            }
        end
    end
    table.sort(list, function(a, b) return a.id > b.id end)
    return { grade = agent.grade, homes = list }
end)

-- An agent looks around an interior before choosing it
lib.callback.register('eg-housing:preview', function(source, interior, spot)
    local agent = Estate.agent(source, config.grade.build)
    spot = point(spot)
    if not agent or not interiors[interior] or not spot or Estate.inside[source] or Estate.fast(source, 'preview', 1500) then return { message = locale('error.retry') } end
    if not Estate.near(source, { x = spot.x, y = spot.y, z = GetEntityCoords(GetPlayerPed(source)).z }, 420.0) then return { message = locale('error.far') } end
    local at, ped = GetEntityCoords(GetPlayerPed(source)), GetPlayerPed(source)
    local home = { id = -source, label = interiors[interior].name, interior = interior, spot = Estate.spotOf(interior, spot), door = { x = at.x, y = at.y, z = at.z - 1.0, h = GetEntityHeading(ped) }, items = {}, missed = 0, keys = {}, status = 'preview', locked = true, garages = {}, area = {} }
    homes[-source] = home
    local result = Estate.enter(source, home, { visit = 600 })
    Bridge.setBucket(source, config.bucket - source)
    result.bucket, result.preview = config.bucket - source, true
    return result
end)
AddEventHandler('eg-housing:left', function(source, id) if id < 0 then homes[id] = nil end end)

-- ---- Garages ----

function Estate.garageName(home) return 'eg_housing_' .. home.id end

function Estate.garage(home)
    if home.status ~= 'live' or #home.garages == 0 then return end
    local spots = {}
    for i, spot in ipairs(home.garages) do spots[i] = vec4(spot.x, spot.y, spot.z, spot.h) end
    local id, name = home.id, Estate.garageName(home)
    Bridge.garage(name, {
        label = home.label, spots = spots,
        access = function(source)
            local player, now = Bridge.player(source), homes[id]
            return now ~= nil and player ~= nil and not Estate.sealed(now) and Estate.can(now, player.id, 'garage')
        end,
    })
end

Bridge.onPark(function(name, source)
    local id = tonumber(tostring(name):match('^eg_housing_(%d+)$'))
    local home = id and homes[id]
    if not home then return end
    if Bridge.parked(name) >= #home.garages then
        Estate.toast(source, locale('garage.full', #home.garages))
        return false
    end
end)
