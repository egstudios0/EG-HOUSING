-- Menus: a home on the market, the resident's home, the agent's list, and papers to sign.
local config = require 'shared.settings'
local shown             -- 'listing' | 'home' | 'agent' | 'offer' | 'market'
local homeId

local function open(name, data)
    shown = name
    -- The home menu covers the screen, the game behind it goes soft
    if name == 'home' then TriggerScreenblurFadeIn(200.0) end
    Focus(true)
    UI(name, data)
end

local function close()
    if shown == 'home' then TriggerScreenblurFadeOut(200.0) end
    shown = nil
    UI('close')
    Focus(false)
end

function OpenListing(id)
    local home = Homes[id]
    if home then open('listing', Listing(home)) end
end

-- ---- Resident ----

local function store()
    local list = {}
    -- Our own furniture first, the game's comes last
    local order = {}
    for _, source in ipairs({ 'own', 'props', 'game' }) do
        for _, model in ipairs(Catalog.order) do if Catalog.items[model].source == source then order[#order + 1] = model end end
    end
    for _, model in ipairs(order) do
        local item = Catalog.items[model]
        if item.source ~= 'game' or config.gameProps and IsModelInCdimage(joaat(model)) then
            list[#list + 1] = { model = model, label = Label(item), price = item.price, group = item.group, image = item.image, color = item.color, kind = item.kind, source = item.source, watt = item.watt, use = item.use, out = Catalog.outside(item), off = item.off }
        end
    end
    return list
end
local stock

local function sets()
    local list = {}
    for i, set in ipairs(Catalog.sets) do
        local price, full, images = 0, 0, {}
        for _, piece in ipairs(set) do
            local item = Catalog.items[piece[1]]
            price, full = price + Catalog.price(piece[1], config.sets), full + item.price
            images[#images + 1] = item.image
        end
        list[i] = { name = set.name, price = price, full = full, images = images }
    end
    return list
end
local finishes = require 'data.finishes'

-- What can be changed on the floors and walls, with the price of every covering
local function surfaces(interior)
    local list = {}
    for i, surface in ipairs(finishes.homes[interior] or {}) do
        local choices = { { name = surface.from, price = 0 } }
        for _, item in ipairs(finishes.list) do
            if finishes.fits(interior, surface.from, item.name) then choices[#choices + 1] = { name = item.name, price = finishes.price(interior, surface.from, item.name) } end
        end
        list[i] = { from = surface.from, part = surface.part, area = surface.area, choices = choices }
    end
    return list
end

function OpenHome(id)
    local data = lib.callback.await('eg-housing:home', false, id)
    if not data then return Toast(locale('error.not_yours')) end
    homeId = id
    stock = stock or store()
    for _, row in ipairs(data.use.rows) do if row.label:sub(1, 1) == '@' then row.label = locale(row.label:sub(2)) end end
    data.waiting = (data.role == 'owner' or data.role == 'tenant') and lib.callback.await('eg-housing:waiting', false) or {}
    data.limits = { cooldown = config.cooldown, notice = config.rent.notice, dues = config.dues, commission = config.commission, rent = config.rent, keys = config.keys, unpaid = config.unpaid, repair = config.police.repair, minutes = config.delivery.minutes, part = config.delivery.part, most = config.delivery.most, guard = config.guard, insurance = config.insurance, locks = config.locks, party = config.party.hours, climate = config.climate, recover = config.recover, refund = config.refund.late }
    data.surfaces, data.layoutLimit = data.furnish and surfaces(data.interior) or {}, config.layouts
    data.rooms = {}
    for i, room in ipairs(Interiors[data.interior].rooms) do data.rooms[i] = room[5] end
    data.fixed = Interiors[data.interior].fixed ~= nil
    data.name, data.layout, data.area = Interiors[data.interior].name, Interiors[data.interior].layout, Interiors[data.interior].area
    open('home', { home = data, store = stock, sets = sets() })
end

local function again() if homeId then OpenHome(homeId) end end

RegisterCommand(config.commands.home, function()
    if Building() or PageOpen() then return end
    local home = InHome()
    if home and not home.visit and MyHome(home.id) then return OpenHome(home.id) end
    local me, best, gap = GetEntityCoords(cache.ped), nil, 45.0
    for id, data in pairs(Homes) do
        if MyHome(id) then
            local away = #(me - vec3(data.door.x, data.door.y, data.door.z))
            if away < gap then best, gap = id, away end
        end
    end
    if best then return OpenHome(best) end
    -- Far away: shows the way home
    for id, data in pairs(Homes) do
        local mine = MyHome(id)
        if mine and mine.role ~= 'key' then
            SetNewWaypoint(data.door.x, data.door.y)
            return Toast(locale('home.waypoint', data.label), true)
        end
    end
    Toast(locale('home.none', config.commands.agent))
end, false)

-- ---- Agents, and the market for everyone ----

local function market()
    local list = {}
    for _, home in pairs(Homes) do
        if not home.sealed and not home.starter and (home.sale or home.lease or home.auction) then list[#list + 1] = Listing(home) end
    end
    table.sort(list, function(a, b) return a.price < b.price end)
    return list
end

RegisterCommand(config.commands.agent, function()
    if Building() or PageOpen() or InHome() then return end
    if AgentAllowed(config.grade.sell) then
        local data = lib.callback.await('eg-housing:agentList', false)
        if data then
            for _, home in ipairs(data.homes) do home.name = Interiors[home.interior].name end
            return open('agent', { grade = data.grade, homes = data.homes, build = config.grade.build, publish = config.grade.publish, agency = lib.callback.await('eg-housing:agency', false) })
        end
    end
    open('market', market())
end, false)

RegisterNetEvent('eg-housing:offered', function(data)
    data.name = Interiors[data.interior].name
    data.area = Interiors[data.interior].area
    open('offer', data)
end)

function OpenAdmin(list) if not PageOpen() then open('admin', { homes = list }) end end

-- ---- A small window for the code of a safe ----

local waiting
function AskCode(kind)
    waiting = promise.new()
    open('code', { kind = kind })
    local code = Citizen.Await(waiting)
    waiting = nil
    close()
    return code
end

-- ---- What the page asks for ----

RegisterNUICallback('close', function(_, cb)
    cb('ok')
    if waiting then return waiting:resolve(nil) end
    if shown == 'offer' then lib.callback.await('eg-housing:answer', false, false) end
    if not Building() then close() end
end)

RegisterNUICallback('code', function(data, cb) cb('ok') if waiting then waiting:resolve(data.code) end end)

RegisterNUICallback('do', function(data, cb)
    local action, id = data.action, data.id
    if action == 'buy' or action == 'rent' or action == 'loan' then
        local result = Call('deal', id, action)
        cb(result)
        if action == 'loan' and result.ok then close() end
    elseif action == 'visit' then
        cb('ok')
        close()
        EnterHome(id, 'visit')
    elseif action == 'answer' then
        shown = 'paper'
        local result = Call('answer', true)
        cb(result)
        if not result.ok then close() end
    elseif action == 'light' or action == 'lightPreset' or action == 'lightAuto' then
        cb(lib.callback.await('eg-housing:' .. action, false, id, table.unpack(data.args or {})) or {}) -- the page already shows it
    elseif action == 'bid' then
        cb(Call('bid', id, data.amount))
    elseif action == 'photoOf' then
        cb(lib.callback.await('eg-housing:photoOf', false, id) or '')
    elseif action == 'guardArm' or action == 'insure' or action == 'climate' or action == 'chime' or action == 'blinds' or action == 'letterDrop' then
        cb(lib.callback.await('eg-housing:' .. action, false, id, table.unpack(data.args or {})) or {}) -- the page already shows it
    elseif action == 'music' then
        cb(lib.callback.await('eg-housing:music', false, data.item, data.track) or {})
    elseif action == 'musicLink' then
        cb(Call('musicLink', data.item, data.url, data.volume))
    elseif action == 'musicVolume' then
        cb(lib.callback.await('eg-housing:musicVolume', false, data.item, data.volume) or {})
    elseif action == 'watch' then
        cb('ok')
        close()
        local result = Call('watch', id)
        if result.ok then EnterWith(result) end
    elseif action == 'adminLog' then
        cb(lib.callback.await('eg-housing:adminLog', false, id) or {})
    elseif action == 'adminDo' then
        local result = Call('adminDo', id, data.what)
        cb(result)
        if result.ok and result.door then
            close()
            Teleport(vec3(result.door.x, result.door.y, result.door.z + 1.0), result.door.h)
        end
    elseif action == 'again' then
        cb('ok')
        again()
    elseif action == 'order' then
        cb(Call('order', id, data.model))
    elseif action == 'way' then
        cb('ok')
        local home = Homes[id] or data
        if home.door then SetNewWaypoint(home.door.x, home.door.y) Toast(locale('home.way'), true) end
    elseif action == 'build' or action == 'edit' then
        cb('ok')
        close()
        Wait(200)
        StartBuilding(data.home)
    elseif action == 'publish' or action == 'delete' then
        local result = Call(action, id)
        cb(result)
        if result.ok then ExecuteCommand(config.commands.agent) end
    elseif action == 'place' then
        cb('ok')
        close()
        if data.yard then PlaceInYard(homeId, data.model, nil, again) else PlaceItem(data.model, nil, data.stay and again or nil) end
    elseif action == 'set' then
        cb('ok')
        close()
        local set = Catalog.set(data.name)
        if set then PlaceItem(set[1][1], { set = set, price = data.price }, again) end
    elseif action == 'put' then
        cb('ok')
        close()
        if data.yard then PlaceInYard(homeId, data.model, { id = id }, again) else PlaceItem(data.model, { id = id }, again) end
    elseif action == 'undo' then
        cb('ok')
        UndoItem()
        again()
    elseif action == 'try' then
        cb('ok')
        close()
        TryFinish(data.from, data.to, again)
    elseif action == 'find' then
        -- Shows which piece is meant
        cb('ok')
        local home = InHome()
        local item = home and home.items[id]
        if item and item.object then
            close()
            local till = GetGameTimer() + 5000
            SetEntityDrawOutlineColor(53, 196, 141, 255)
            SetEntityDrawOutline(item.object, true)
            while GetGameTimer() < till do Wait(100) end
            if DoesEntityExist(item.object) then SetEntityDrawOutline(item.object, false) end
        end
    else
        local calls = { store = 'itemStore', sellItem = 'itemSell', keyGive = 'keyGive', keySet = 'keySet', keyTake = 'keyTake', pay = 'pay', internet = 'internet', list = 'list', notice = 'notice', lock = 'lock', repair = 'repair', collect = 'collect', finish = 'finish', layoutSave = 'layoutSave', layoutUse = 'layoutUse', layoutDrop = 'layoutDrop', guardBuy = 'guardBuy', locks = 'locks', party = 'party', cityBuy = 'cityBuy', keyShare = 'keyShare', gift = 'gift' }
        if not calls[action] then return cb('ok') end
        local arguments = data.args or {}
        if action == 'keyGive' or action == 'gift' then
            local target = NearestPlayer(4.0)
            if not target then Toast(locale('key.nobody')) return cb({}) end
            arguments = { GetPlayerServerId(target) }
        end
        cb(Call(calls[action], id, table.unpack(arguments)))
        if shown == 'home' then again() end
    end
end)
AddEventHandler('onResourceStop', function(resource) if resource == cache.resource and shown == 'home' then TriggerScreenblurFadeOut(0.0) end end)
