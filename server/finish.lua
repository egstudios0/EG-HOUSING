-- Floors and walls, and saved layouts of the furniture.
local config = require 'shared.settings'
local finishes = require 'data.finishes'
local homes = Estate.homes

local function furnisher(source, id)
    local home, player = homes[math.tointeger(tonumber(id))], Bridge.player(source)
    if home and home.status == 'live' and player and Estate.can(home, player.id, 'furnish') then return home, player end
end

-- to == from puts the home's own covering back, that is free
lib.callback.register('eg-housing:finish', function(source, id, from, to)
    local home, player = furnisher(source, id)
    if not home or type(from) ~= 'string' or type(to) ~= 'string' or Estate.fast(source, 'finish', 400) then return { message = locale('error.retry') } end
    local surface = finishes.surface(home.interior, from)
    if not surface or to ~= from and not finishes.fits(home.interior, from, to) then return { message = locale('error.retry') } end
    return Estate.lock({ 'home' .. home.id, 'person' .. player.id }, function()
        local live = Estate.living(home)
        if (live.finish[from] or from) == to then return { message = locale('finish.has') } end
        if to ~= from then
            local cost = finishes.price(home.interior, from, to)
            if not Bridge.pay(source, 'bank', cost, 'estate-finish') then return { message = locale('error.money') } end
            Bridge.statement(player.id, locale('bank.finish'), cost, home.label, 'withdraw')
            Estate.log(home.id, player.id, 'finish', cost, from .. ' > ' .. to)
        end
        live.finish[from] = to ~= from and to or nil
        Estate.touch(home)
        for _, target in ipairs(Estate.people(home.id)) do TriggerClientEvent('eg-housing:finish', target, home.id, live.finish) end
        return { ok = true, message = locale(to ~= from and 'finish.done' or 'finish.own') }
    end)
end)

-- ---- Layouts: where every piece stands, in millimeters and tenths of a degree ----

local function round(value, by) return math.floor(value * by + 0.5) end

lib.callback.register('eg-housing:layoutSave', function(source, id, name)
    local home = furnisher(source, id)
    if not home or type(name) ~= 'string' or Estate.fast(source, 'layout', 800) then return { message = locale('error.retry') } end
    name = name:gsub('[%c<>]', ''):gsub('^%s+', ''):gsub('%s+$', '')
    if name == '' or not utf8.len(name) then return { message = locale('layout.name_missing') } end
    if utf8.len(name) > 24 then name = name:sub(1, utf8.offset(name, 25) - 1) end
    local live, list = Estate.living(home), {}
    for item, data in pairs(home.items) do
        if data.placed and not data.yard then list[#list + 1] = { item, round(data.x, 1000), round(data.y, 1000), round(data.z, 1000), round(data.h, 10), round(data.rx or 0, 10), round(data.ry or 0, 10) } end
    end
    if #list == 0 then return { message = locale('layout.empty') } end
    -- The same name is written over
    for _, layout in ipairs(live.layouts) do
        if layout.name == name then
            layout.at = list
            Estate.touch(home)
            return { ok = true, message = locale('layout.saved') }
        end
    end
    if #live.layouts >= config.layouts then return { message = locale('layout.limit', config.layouts) } end
    live.layouts[#live.layouts + 1] = { name = name, at = list }
    Estate.touch(home)
    return { ok = true, message = locale('layout.saved') }
end)

lib.callback.register('eg-housing:layoutUse', function(source, id, index)
    local home = furnisher(source, id)
    local layout = home and Estate.living(home).layouts[math.tointeger(index)]
    if not layout or Estate.fast(source, 'layout', 800) then return { message = locale('error.retry') } end
    return Estate.lock({ 'home' .. home.id }, function()
        local at = {}
        for _, row in ipairs(layout.at) do if home.items[row[1]] then at[row[1]] = { x = row[2] / 1000, y = row[3] / 1000, z = row[4] / 1000, h = row[5] / 10, rx = row[6] / 10, ry = row[7] / 10 } end end
        Estate.arrange(home, at)
        return { ok = true, message = locale('layout.used', layout.name) }
    end)
end)

lib.callback.register('eg-housing:layoutDrop', function(source, id, index)
    local home = furnisher(source, id)
    index = math.tointeger(index)
    if not home or not index or not Estate.living(home).layouts[index] or Estate.fast(source, 'layout', 800) then return { message = locale('error.retry') } end
    table.remove(home.live.layouts, index)
    Estate.touch(home)
    return { ok = true, message = locale('layout.gone') }
end)
