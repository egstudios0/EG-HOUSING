-- Keeps the pictures client/photo.lua takes. Only for the admin who was asked to take them, and only for models of the catalogue.
local config = require 'shared.settings'
local catalog = require 'data.catalog'
local taking = {}       -- [source] = { [model] = true }

local function read() return json.decode(LoadResourceFile(cache.resource, 'html/game/list.json') or '[]') or {} end

local ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
local VALUE = {}
for i = 1, #ALPHABET do VALUE[ALPHABET:byte(i)] = i - 1 end
local function decode(text)
    local out = {}
    for i = 1, #text - 3, 4 do
        local a, b, c, d = text:byte(i, i + 3)
        local n = (VALUE[a] or 0) << 18 | (VALUE[b] or 0) << 12 | (VALUE[c] or 0) << 6 | (VALUE[d] or 0)
        out[#out + 1] = string.char(n >> 16 & 255, n >> 8 & 255, n & 255)
        if i % 60000 == 1 and i > 1 then Wait(0) end -- big pictures must not hold up the server
    end
    local all = table.concat(out)
    return all:sub(1, #all - (text:sub(-2) == '==' and 2 or text:sub(-1) == '=' and 1 or 0))
end

lib.addCommand(config.commands.photo, {
    help = locale('command.photo'), restricted = config.admin,
    params = { { name = 'id', type = 'number', optional = true, help = locale('command.photo_id') }, { name = 'all', type = 'string', optional = true, help = locale('command.photo_all') } },
}, function(source, args)
    local target = args.id or source
    if not target or target == 0 or not GetPlayerName(target) then return end
    local have, list = {}, {}
    if args.all ~= 'all' then -- A black picture is only a few hundred bytes and is taken again
        for _, model in ipairs(read()) do have[model] = #(LoadResourceFile(cache.resource, ('html/game/%s.webp'):format(model)) or '') > 1000 or nil end
    end
    taking[target] = {}
    for _, model in ipairs(catalog.order) do
        if catalog.items[model].source == 'game' and not catalog.items[model].off and not have[model] then
            list[#list + 1] = model
            taking[target][model] = true
        end
    end
    TriggerClientEvent('eg-housing:photos', target, list)
end)

RegisterNetEvent('eg-housing:photo', function(model, image)
    local source = source
    if not taking[source] or not taking[source][model] or type(image) ~= 'string' or #image > 200000 or #image % 4 ~= 0 or image:find('[^%w%+/=]') then return end
    local data = decode(image)
    if data:sub(1, 4) ~= 'RIFF' or data:sub(9, 12) ~= 'WEBP' then return end
    taking[source][model] = nil
    if not SaveResourceFile(cache.resource, ('html/game/%s.webp'):format(model), data, #data) then return end
    local list = read()
    for _, other in ipairs(list) do if other == model then return end end
    list[#list + 1] = model
    SaveResourceFile(cache.resource, 'html/game/list.json', json.encode(list), -1)
end)

RegisterNetEvent('eg-housing:photosDone', function()
    if not taking[source] then return end
    taking[source] = nil
    lib.print.info(('%d pictures are ready. Type: refresh; ensure %s'):format(#read(), cache.resource))
end)
AddEventHandler('playerDropped', function() taking[source] = nil end)

-- ---- Pictures for the windows and of the game's apartments ----

local scenes = {}       -- [source] = { [name] = true }
lib.addCommand(config.commands.view, { help = locale('command.view'), restricted = config.admin, params = { { name = 'id', type = 'number', optional = true, help = locale('command.photo_id') } } }, function(source, args)
    local target = args.id or source
    if not target or target == 0 or not GetPlayerName(target) then return end
    scenes[target] = {}
    for name in pairs(config.views) do for _, time in ipairs({ 'day', 'dusk', 'night' }) do scenes[target][name .. '_' .. time] = true end end
    for i, interior in ipairs(Estate.interiors) do if interior.fixed then scenes[target]['home_' .. i] = true end end
    TriggerClientEvent('eg-housing:scenes', target)
end)

RegisterNetEvent('eg-housing:scene', function(name, image)
    local source = source
    if not scenes[source] or not scenes[source][name] or type(image) ~= 'string' or #image > 2000000 or #image % 4 ~= 0 or image:find('[^%w%+/=]') then return end
    scenes[source][name] = nil
    local data = decode(image)
    local home = name:match('^home_(%d+)$')
    if home then
        if data:sub(1, 4) == 'RIFF' then SaveResourceFile(cache.resource, ('html/homes/%02d.webp'):format(tonumber(home)), data, #data) end
    elseif data:sub(1, 2) == '\255\216' then
        SaveResourceFile(cache.resource, ('html/view/%s.jpg'):format(name), data, #data)
        local list = json.decode(LoadResourceFile(cache.resource, 'html/view/list.json') or '[]') or {}
        for _, other in ipairs(list) do if other == name then return end end
        list[#list + 1] = name
        SaveResourceFile(cache.resource, 'html/view/list.json', json.encode(list), -1)
    end
end)
AddEventHandler('playerDropped', function() scenes[source] = nil end)
