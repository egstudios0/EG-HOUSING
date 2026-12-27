-- Lights of the rooms, inner doors, litter and the rubbish bag.
local config = require 'shared.settings'
local lit = {}          -- lights that shine right now: { at, r, g, b, power, fill, range }
local litter = {}       -- { object, at }
local bag, carried

local function night()
    local hour = Bridge.hour()
    return hour >= 19 or hour < 7
end

local function rgb(color) return tonumber(color:sub(2, 3), 16), tonumber(color:sub(4, 5), 16), tonumber(color:sub(6, 7), 16) end

-- ---- Lights ----

local counts
function DrawLights()
    local home = InHome()
    lit = {}
    if not home then return end
    local scene, data = home.scene, home.data
    local on = home.power and not scene.away and (not scene.evening or night())
    counts = {}
    for _, spot in ipairs(data.lights) do counts[spot[3]] = (counts[spot[3]] or 0) + 1 end
    for i, spot in ipairs(data.lights) do
        local light, room = scene.lights[spot[3]], data.rooms[spot[3]]
        if on and light and light.on then
            local r, g, b = rgb(light.color)
            local strength = (light.level / 100) ^ 1.6
            lit[#lit + 1] = {
                at = Inside(spot[1], spot[2], data.height - 0.06), r = r, g = g, b = b, power = 4.2 * strength * config.light.power, reach = data.height + 2.0,
                -- One soft light for every room, on its first spot. It stays inside the walls
                fill = counts[spot[3]] and 1.5 * strength * config.light.fill or nil,
                middle = Inside(room[1] + room[3] / 2, room[2] + room[4] / 2, data.height * 0.55), range = math.min(room[3], room[4]) * 0.5 + 1.0, long = math.max(room[3], room[4]) / math.min(room[3], room[4]),
                side = room[3] >= room[4], half = math.max(room[3], room[4]) / 4,
            }
            counts[spot[3]] = nil
        end
    end
    if home.lamp then SetEntityVisible(home.lamp, #lit > 0, false) end
end

CreateThread(function()
    while true do
        if #lit > 0 then
            for i = 1, #lit do
                local light = lit[i]
                DrawSpotLight(light.at.x, light.at.y, light.at.z, 0.0, 0.0, -1.0, light.r, light.g, light.b, light.reach, light.power, 0.0, 62.0, 3.0)
                if light.fill then
                    local m = light.middle
                    if light.long > 1.5 then
                        local x, y = light.side and light.half or 0.0, light.side and 0.0 or light.half
                        DrawLightWithRange(m.x - x, m.y - y, m.z, light.r, light.g, light.b, light.range, light.fill)
                        DrawLightWithRange(m.x + x, m.y + y, m.z, light.r, light.g, light.b, light.range, light.fill)
                    else
                        DrawLightWithRange(m.x, m.y, m.z, light.r, light.g, light.b, light.range, light.fill)
                    end
                end
            end
            Wait(0)
        else
            Wait(250)
        end
    end
end)

RegisterNetEvent('eg-housing:lights', function(id, lights, evening, away)
    local home = InHome()
    if not home or home.id ~= id then return end
    home.scene.lights, home.scene.evening, home.scene.away = lights, evening, away
    DrawLights()
end)

-- ---- Inner doors ----

local OPEN = -82.0
local function swing(door)
    local from, to, start = door.now, door.open and OPEN or 0.0, GetGameTimer()
    door.turn = (door.turn or 0) + 1
    local mine = door.turn
    CreateThread(function()
        SetEntityCollision(door.object, false, false) -- nobody gets stuck in a moving door
        while door.turn == mine and DoesEntityExist(door.object) do
            local t = math.min(1.0, (GetGameTimer() - start) / 420)
            door.now = from + (to - from) * t * t * (3 - 2 * t)
            SetEntityRotation(door.object, 0.0, 0.0, door.heading + door.now, 2, true)
            if t >= 1.0 then break end
            Wait(0)
        end
        if door.turn == mine and DoesEntityExist(door.object) then SetEntityCollision(door.object, true, true) end
    end)
end

RegisterNetEvent('eg-housing:door', function(id, index, open)
    local home = InHome()
    local door = home and home.id == id and home.doors[index]
    if not door then return end
    door.open = open == true
    if #(GetEntityCoords(cache.ped) - GetEntityCoords(door.object)) < 12.0 then PlaySoundFromEntity(-1, open and 'DOOR_OPEN' or 'DOOR_CLOSE', door.object, 'GTAO_APT_DOOR_DOWNSTAIRS_GENERIC_SOUNDS', false, 0) end
    swing(door)
end)

local function buildDoors(home)
    home.doors = {}
    for i, data in ipairs(home.data.doors) do
        local object = Prop(data[1], Inside(data[2], data[3], 0.0), data[4] + 0.0)
        if object then
            local door = { object = object, heading = data[4] + 0.0, open = home.scene.open[i] == true, now = 0.0 }
            if door.open then
                door.now = OPEN
                SetEntityRotation(object, 0.0, 0.0, door.heading + OPEN, 2, true)
            end
            home.doors[i] = door
            Target.entity(object, { { name = 'eg-housing:door' .. i, icon = 'fa-solid fa-door-open', label = locale('door.inner'), distance = 2.0, onSelect = function() lib.callback.await('eg-housing:door', false, i) end } })
        end
    end
end

-- ---- Litter ----

local PIECES = { 'ng_proc_litter_plasbot1', 'ng_proc_litter_plasbot2', 'ng_proc_food_burg02a', 'ng_proc_sodacan_01a', 'ng_proc_beerbottle_01a', 'ng_proc_food_chips01a', 'ng_proc_paper_01a', 'prop_cs_crisps_01', 'ng_proc_sodacup_01a', 'prop_pizza_box_02' }

-- The same places for everyone: they come from the number of the home and of the piece
local function placeOf(home, i)
    local rooms = home.data.rooms
    local room = rooms[(home.id * 3 + i * 7) % #rooms + 1]
    local u, v = ((home.id * 0.37 + i * 0.618) % 1.0) * 0.7 + 0.15, ((home.id * 0.71 + i * 0.414) % 1.0) * 0.7 + 0.15
    return Inside(room[1] + room[3] * u, room[2] + room[4] * v, 0.02), (i * 77.0) % 360.0
end

local function sweep()
    if not lib.progressCircle({
        duration = config.dirt.time, label = locale('dirt.sweeping'), position = 'bottom', canCancel = true, disable = { move = true, combat = true },
        anim = { dict = 'amb@world_human_janitor@male@idle_a', clip = 'idle_a', flag = 1 },
        prop = { model = joaat('prop_tool_broom'), bone = 28422, pos = vec3(-0.005, 0.0, 0.0), rot = vec3(360.0, 360.0, 0.0) },
    }) then return end
    Call('sweep')
end

local function takeBag()
    if carried then return end
    local result = Call('bag')
    if not result.ok then return end
    local hash = LoadModel('prop_cs_rub_binbag_01')
    if not hash then return end
    carried = CreateObjectNoOffset(hash, 0.0, 0.0, 0.0, false, false, false)
    SetEntityCollision(carried, false, false)
    AttachEntityToEntity(carried, cache.ped, GetPedBoneIndex(cache.ped, 57005), 0.12, 0.0, -0.05, 220.0, 120.0, 0.0, true, true, false, true, 1, true)
end

function DropBag()
    if not carried then return end
    if DoesEntityExist(carried) then DeleteEntity(carried) end
    carried = nil
end

local function showDirt(home, count, rubbish)
    for i = count + 1, #litter do
        Target.removeEntity(litter[i])
        Remove(litter[i])
        litter[i] = nil
    end
    for i = #litter + 1, count do
        local at, turn = placeOf(home, i)
        local object
        for k = 0, #PIECES - 1 do
            local name = PIECES[(i + k) % #PIECES + 1]
            if IsModelInCdimage(joaat(name)) then object = Prop(name, at, turn, false) break end
        end
        if not object or InHome() ~= home then Remove(object) return end
        litter[i] = object
        Target.entity(object, { { name = 'eg-housing:sweep' .. i, icon = 'fa-solid fa-broom', label = locale('dirt.sweep'), distance = 2.0, canInteract = function() return not home.visit end, onSelect = sweep } })
    end
    if rubbish and not bag then
        local room = home.data.rooms[1]
        for _, other in ipairs(home.data.rooms) do if other[5] == 'kitchen' then room = other end end
        bag = Prop('prop_cs_rub_binbag_01', Inside(room[1] + room[3] * 0.5, room[2] + room[4] * 0.8, 0.05), 40.0, false)
        if bag then Target.entity(bag, { { name = 'eg-housing:bag', icon = 'fa-solid fa-trash', label = locale('dirt.take'), distance = 2.0, canInteract = function() return not home.visit end, onSelect = takeBag } }) end
    elseif not rubbish and bag then
        Target.removeEntity(bag)
        Remove(bag)
        bag = nil
    end
end
RegisterNetEvent('eg-housing:dirt', function(id, count, rubbish)
    local home = InHome()
    if home and home.id == id then showDirt(home, count, rubbish) end
end)

-- ---- With the home ----

function StartLiving(home)
    if home.data.lamp then home.lamp = Prop(home.data.lamp, home.origin, 0.0, false) end
    buildDoors(home)
    DrawLights()
    DressHome(home.scene.finish)
    if not home.visit then showDirt(home, home.scene.spots or 0, home.scene.trash) end
end

function StopLiving(old)
    UndressHome()
    lit = {}
    Remove(old.lamp)
    for _, door in pairs(old.doors or {}) do
        door.turn = -1
        Target.removeEntity(door.object)
        Remove(door.object)
    end
    showDirt(old, 0, false)
    DropBag()
end

-- The evening and the morning change what shines
CreateThread(function()
    while true do
        Wait(15000)
        if InHome() then DrawLights() end
    end
end)
AddEventHandler('onResourceStop', function(resource) if resource == cache.resource then DropBag() end end)
