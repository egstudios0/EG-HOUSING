-- Furniture inside a home: showing it, and sitting, sleeping, storing, switching.
local config = require 'shared.settings'
local using             -- { stop }
local lamps = {}        -- [id] = { at, range } of everything that shines

local function world(item, x, y, z)
    local yaw = math.rad(item.h)
    local at = item.origin and function(a, b, c) return item.origin + vec3(a, b, c) end or Inside
    return at(item.x + x * math.cos(yaw) - y * math.sin(yaw), item.y + x * math.sin(yaw) + y * math.cos(yaw), item.z + z)
end

-- Size of a model of the game, read once
local sizes = {}
function SizeOf(model)
    local data = Catalog.items[model]
    if data and data.size then return data.size, vec3(0.0, 0.0, 0.0) end
    if not sizes[model] then
        local low, high = GetModelDimensions(joaat(model))
        sizes[model] = { high - low, vec3((low.x + high.x) / 2, (low.y + high.y) / 2, low.z) }
    end
    return sizes[model][1], sizes[model][2]
end

-- ---- Sitting and lying ----

function StopUsing()
    if not using then return end
    local old = using
    using = nil
    ClearPedTasks(cache.ped)
    FreezeEntityPosition(cache.ped, false)
    SetEntityCollision(cache.ped, true, true)
    if old.back then SetEntityCoordsNoOffset(cache.ped, old.back.x, old.back.y, old.back.z, false, false, false) end
    UI('hint')
end

local function hold(text)
    local mine = { back = GetEntityCoords(cache.ped) }
    using = mine
    UI('hint', { text = text })
    CreateThread(function()
        Wait(700)
        while using == mine do
            if IsControlJustPressed(0, 73) or IsControlJustPressed(0, 22) or IsControlJustPressed(0, 32) or IsControlJustPressed(0, 33) or IsEntityDead(cache.ped) then StopUsing() end
            Wait(0)
        end
    end)
end

local function freeSeat(item, data)
    local size = SizeOf(item.model)
    local seats = data.seats or { { 0.0, -size.y * 0.05, math.min(0.5, size.z * 0.55), 180.0 } }
    local me, best, gap = GetEntityCoords(cache.ped), nil, math.huge
    for _, seat in ipairs(seats) do
        local at = world(item, seat[1], seat[2], seat[3])
        local taken = false
        for _, player in ipairs(GetActivePlayers()) do
            local ped = GetPlayerPed(player)
            if ped ~= cache.ped and #(GetEntityCoords(ped).xy - at.xy) < 0.4 then taken = true end
        end
        local away = #(at - me)
        if not taken and away < gap then best, gap = { at = at, h = item.h + seat[4] }, away end
    end
    return best
end

local function sit(item, data)
    local seat = freeSeat(item, data)
    if not seat then return Toast(locale('use.taken')) end
    StopUsing()
    hold(locale('use.stand'))
    TaskStartScenarioAtPosition(cache.ped, 'PROP_HUMAN_SEAT_CHAIR_MP_PLAYER', seat.at.x, seat.at.y, seat.at.z, seat.h, -1, true, true)
end

local function sleep(item, data)
    local seat = freeSeat(item, data)
    if not seat then return Toast(locale('use.taken')) end
    StopUsing()
    lib.requestAnimDict('timetable@tracy@sleep@')
    hold(locale('use.get_up'))
    SetEntityCollision(cache.ped, false, false)
    SetEntityCoordsNoOffset(cache.ped, seat.at.x, seat.at.y, seat.at.z + 0.95, false, false, false)
    SetEntityHeading(cache.ped, item.h)
    FreezeEntityPosition(cache.ped, true)
    TaskPlayAnim(cache.ped, 'timetable@tracy@sleep@', 'base', 4.0, -4.0, -1, 1, 0.0, false, false, false)
    local mine = using
    if not item.yard then Resting(item, function() return using == mine and mine ~= nil end) end
end

local function play(dict, clip, time, text)
    lib.progressCircle({ duration = time, label = text, position = 'bottom', canCancel = true, disable = { move = true, combat = true }, anim = { dict = dict, clip = clip, flag = 1 } })
end

local function openStash(item, code)
    local result = lib.callback.await('eg-housing:stash', false, item.id, code) or {}
    if result.ask then
        local answer = AskCode(result.ask)
        if answer then return openStash(item, answer) end
        return
    end
    if not result.ok then return Toast(result.message or locale('error.retry')) end
    Inventory.open(result.stash)
end

-- ---- What the eye shows on a piece ----

-- Pieces that move together
local chosen = {}
local function forget()
    for id, item in pairs(chosen) do
        chosen[id] = nil
        if item.object and DoesEntityExist(item.object) then SetEntityDrawOutline(item.object, false) end
    end
end
function ChosenItems() return chosen end
ForgetChosen = forget

local function choose(item)
    local on = not chosen[item.id]
    chosen[item.id] = on and item or nil
    SetEntityDrawOutlineColor(63, 182, 255, 255)
    SetEntityDrawOutline(item.object, on)
    local count = 0
    for _ in pairs(chosen) do count = count + 1 end
    Toast(count > 0 and locale('use.chosen', count) or locale('use.none_chosen'), true)
end

local function options(item, data)
    local home = item.yard and { id = item.yard } or InHome()
    local function resident() return not home.visit and not home.thief end
    local function thief() return home.thief == true end
    local function furnish() local mine = MyHome(home.id) return mine ~= nil and mine.furnish == true end
    local list = {}
    local function add(name, icon, text, action, check) list[#list + 1] = { name = ('eg-housing:%s%d'):format(name, item.id), icon = 'fa-solid ' .. icon, label = text, distance = 2.0, canInteract = check or resident, onSelect = action } end
    -- Nobody sits on a chair that lies on its side
    local upright = math.abs(item.rx or 0.0) < 20.0 and math.abs(item.ry or 0.0) < 20.0
    if (data.use == 'sit' or data.use == 'sleep') and not upright then
    elseif data.use == 'sit' then add('sit', 'fa-chair', locale('use.sit'), function() sit(item, data) end)
    elseif data.use == 'sleep' then add('sleep', 'fa-bed', locale('use.lie'), function() sleep(item, data) end)
    elseif data.use == 'storage' then add('open', 'fa-box-open', locale('use.open'), function() openStash(item) end) add('loot', 'fa-hand', locale('rob.search'), function() Loot(item) end, thief)
    elseif data.use == 'safe' then add('safe', 'fa-vault', locale('use.safe'), function() openStash(item) end) add('crack', 'fa-screwdriver', locale('rob.crack'), function() Loot(item, true) end, thief)
    elseif data.use == 'wardrobe' then add('dress', 'fa-shirt', locale('use.dress'), Bridge.wardrobe) add('open', 'fa-box-open', locale('use.open'), function() openStash(item) end) add('loot', 'fa-hand', locale('rob.search'), function() Loot(item) end, thief)
    elseif data.use == 'wash' then add('wash', 'fa-hands-bubbles', locale('use.wash'), function() play('missheist_agency3aig_23', 'urinal_sink_loop', 4000, locale('use.washing')) ClearPedBloodDamage(cache.ped) end)
    elseif data.use == 'cook' then add('cook', 'fa-kitchen-set', locale('use.cook'), function() if item.yard then play('amb@prop_human_bbq@male@base', 'base', 6000, locale('use.cooking')) else Cook(item) end end)
    elseif data.use == 'bathe' and not item.yard then add('bathe', 'fa-shower', locale('use.bathe'), function() Bathe(item) end)
    elseif (data.use == 'dart' or data.use == 'arcade') and not item.yard then add('play', data.use == 'dart' and 'fa-bullseye' or 'fa-gamepad', locale('use.play'), function() Play(item, data.use) end, function() return resident() and home.power end)
    elseif data.use == 'music' and not item.yard then add('music', 'fa-music', locale('use.music'), function() PickMusic(item) end, function() return resident() and home.power end)
    elseif data.use == 'fire' then add('fire', 'fa-fire', locale('use.fire'), function() lib.callback.await(item.yard and 'eg-housing:fire' or 'eg-housing:itemPower', false, item.id) end)
    elseif data.use == 'pet' and not item.yard then add('pet', 'fa-paw', locale('use.pet'), function() TriggerEvent('la_pets:bed', GetEntityCoords(item.object), item.h) end, function() return resident() and GetResourceState('la_pets') == 'started' end)
    elseif (data.use == 'lamp' or data.use == 'tv') and not item.yard then
        add('switch', data.use == 'tv' and 'fa-tv' or 'fa-lightbulb', locale('use.switch'), function() lib.callback.await('eg-housing:itemPower', false, item.id) end, function() return resident() and home.power end)
    end
    if (data.use == 'storage' or data.use == 'wardrobe') and not item.yard then
        add('hide', 'fa-book', locale('guard.hide_open'), function() OpenHide() end, function() local mine = MyHome(home.id) return mine ~= nil and mine.hide == true end)
        add('probe', 'fa-magnifying-glass', locale('guard.hide_search'), function() OpenHide(true) end, function() local _, _, kind = Bridge.job() return kind == 'leo' and MyHome(home.id) == nil end)
    end
    add('move', 'fa-up-down-left-right', locale('use.move'), function()
        if item.yard then return PlaceInYard(item.yard, item.model, { id = item.id, item = item }) end
        PlaceItem(item.model, { id = item.id, item = item, group = chosen[item.id] and chosen or nil })
    end, furnish)
    if not item.yard then
        add('pick', 'fa-object-group', locale('use.choose'), function() choose(item) end, function() return furnish() and not chosen[item.id] end)
        add('drop', 'fa-object-ungroup', locale('use.unchoose'), function() choose(item) end, function() return furnish() and chosen[item.id] ~= nil end)
    end
    add('same', 'fa-clone', locale('use.same'), function() if item.yard then PlaceInYard(item.yard, item.model, { like = item }) else PlaceItem(item.model, { like = item }) end end, furnish)
    add('store', 'fa-box', locale('use.store'), function() Call('itemStore', item.id) end, furnish)
    return list
end

ItemOptions = options

-- ---- Showing ----

local function hide(item)
    chosen[item.id] = nil
    StopFlame(item)
    if item.target then Target.removeEntity(item.object) end
    Remove(item.object)
    lamps[item.id] = nil
end

function HideItem(item, hidden)
    if item.object and DoesEntityExist(item.object) then
        SetEntityVisible(item.object, not hidden, false)
        SetEntityCollision(item.object, not hidden, not hidden)
    end
end

function ShowItem(item)
    local home = InHome()
    local data = Catalog.items[item.model]
    if not home or not data then return end
    if home.items[item.id] then hide(home.items[item.id]) end
    home.items[item.id] = item
    local object = Prop(item.model, Inside(item.x, item.y, item.z), item.h, not (data.flat or data.wall), item.rx, item.ry)
    if not object then return end
    if InHome() ~= home or home.items[item.id] ~= item then return Remove(object) end -- left or changed while the model was loading
    item.object = object
    SetEntityLodDist(object, 200)
    item.target = true
    Target.entity(object, options(item, data))
    if data.use == 'fire' then StartFlame(item, 0.17, config.flame) end
    if (data.use == 'lamp' or data.use == 'tv' or data.use == 'fire') then
        local size = SizeOf(item.model)
        local glow = data.glow or data.use == 'tv' and { 0.0, -0.5, size.z * 0.6, 3.2 } or { 0.0, 0.0, math.max(0.25, size.z * 0.85), 4.0 }
        lamps[item.id] = { at = world(item, glow[1], glow[2], glow[3]), range = glow[4], tv = data.use == 'tv', fire = data.use == 'fire', on = item.power, item = item }
    end
end

function ClearItems(home)
    for _, item in pairs(home.items) do hide(item) end
    lamps = {}
end

RegisterNetEvent('eg-housing:item', function(id, item, data)
    local home = InHome()
    if not home or home.id ~= id then return end
    if data then return ShowItem(data) end
    if home.items[item] then
        hide(home.items[item])
        home.items[item] = nil
    end
end)

-- A television that is off has a dark screen
local function darkScreen(item)
    local a, b, c, d = world(item, -0.66, -0.0075, 0.1), world(item, 0.66, -0.0075, 0.1), world(item, 0.66, -0.0075, 0.83), world(item, -0.66, -0.0075, 0.83)
    DrawPoly(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z, 6, 7, 9, 255)
    DrawPoly(a.x, a.y, a.z, c.x, c.y, c.z, d.x, d.y, d.z, 6, 7, 9, 255)
end

CreateThread(function()
    while true do
        local home = InHome()
        if home and next(lamps) then
            local flicker = 0.8 + 0.2 * math.sin(GetGameTimer() / 170) * math.sin(GetGameTimer() / 430)
            for _, lamp in pairs(lamps) do
                if lamp.fire then
                    if lamp.on then DrawLightWithRange(lamp.at.x, lamp.at.y, lamp.at.z, 255, 140, 60, lamp.range, 2.2 * flicker) end
                elseif lamp.on and home.power then
                    if lamp.tv then DrawLightWithRange(lamp.at.x, lamp.at.y, lamp.at.z, 255, 170, 190, lamp.range, 0.9 * flicker)
                    else DrawLightWithRange(lamp.at.x, lamp.at.y, lamp.at.z, 255, 206, 146, lamp.range, 2.4) end
                elseif lamp.item.model == 'le_tv' and (lamp.item.rx or 0.0) == 0.0 and (lamp.item.ry or 0.0) == 0.0 then
                    darkScreen(lamp.item)
                end
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)
