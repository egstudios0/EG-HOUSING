-- The home itself: built under the door for the people inside, gone when they leave.
local config = require 'shared.settings'
local home              -- { id, label, interior, data, origin, door, objects, window, items, visit, power }
local moving = false

function InHome() return home end

-- Point measured from the corner of the home -> world
function Inside(x, y, z) return home.origin + vec3(x, y, z) end

local function origin(interior, spot)
    if interior.fixed then return vec3(interior.fixed[1], interior.fixed[2], interior.fixed[3]) end
    local b = interior.bounds
    return vec3(spot.x - (b[1] + b[3]) / 2, spot.y - (b[2] + b[4]) / 2, spot.z)
end

local function daylight()
    local hour = Bridge.hour()
    return hour >= 6 and hour < 20
end

local function sky(on)
    Bridge.weather(on)
    if on then
        Wait(0)
        NetworkOverrideClockMillisecondsPerGameMinute(99999999)
        NetworkOverrideClockTime(config.light.hour, config.light.minute, 0)
        SetRainLevel(0.0)
    end
end

local function build(result)
    local interior = Interiors[result.interior]
    local new = { id = result.id, label = result.label, interior = result.interior, data = interior, origin = origin(interior, result.spot), door = result.door, objects = {}, items = {}, visit = result.visit, power = result.power, preview = result.preview, watch = result.watch, thief = result.thief, scene = result.scene }
    for _, name in ipairs(interior.models) do
        local object = Prop(name, new.origin)
        if not object then
            for _, done in ipairs(new.objects) do Remove(done) end
            return
        end
        SetEntityLodDist(object, 500)
        new.objects[#new.objects + 1] = object
    end
    return new
end

local function window()
    if not home or not home.data.window then return end
    local bright = daylight()
    if bright and not home.window then
        home.window = Prop(home.data.window, home.origin, 0.0, false)
    elseif not bright and home.window then
        Remove(home.window)
        home.window = nil
    end
end

function SetPower(on)
    if not home then return end
    home.power = on
    DrawLights()
end
RegisterNetEvent('eg-housing:power', function(id, on) if home and home.id == id then SetPower(on) end end)

local function clear()
    if not home then return end
    local old = home
    home = nil
    ClearItems(old)
    ForgetItems()
    StopLiving(old)
    for _, object in ipairs(old.objects) do Remove(object) end
    Remove(old.window)
    if old.exit then Target.removeZone(old.exit) end
    UI('visit')
end

local function enterWith(result, quiet)
    if not result or not result.ok then return false end
    moving = true
    if not quiet then Fade(true) end
    FreezeEntityPosition(cache.ped, true)
    local built = build(result)
    if not built then
        moving = false
        lib.callback.await('eg-housing:leave', false)
        FreezeEntityPosition(cache.ped, false)
        Fade(false)
        Toast(locale('door.not_loaded'))
        return false
    end
    if home then clear() end
    home = built
    sky(true)
    StartLiving(home)
    window()
    if result.watch then
        for _, item in ipairs(result.items or {}) do ShowItem(item) end
        moving = false
        Fade(false)
        CreateThread(function() Watch(built) end)
        return true
    end

    local spawn = home.data.spawn
    Teleport(Inside(spawn.x, spawn.y, 1.0), spawn.h)
    -- Nobody is let go before the floor is there
    local limit = GetGameTimer() + 8000
    while not HasCollisionLoadedAroundEntity(cache.ped) and GetGameTimer() < limit do Wait(50) end
    for _, item in ipairs(result.items or {}) do ShowItem(item) end
    FreezeEntityPosition(cache.ped, false)

    local mine = home
    local at = Inside(home.data.door.x, home.data.door.y, 1.1)
    local function lives() return not mine.visit and (MyHome(mine.id) ~= nil) end
    mine.exit = Target.zone({
        coords = at, radius = 0.9, drawSprite = true, options = {
            { name = 'eg-housing:out', icon = 'fa-solid fa-door-open', label = locale('door.leave'), distance = 2.2, onSelect = function() LeaveHome() end },
            { name = 'eg-housing:inlock', icon = 'fa-solid fa-key', label = locale('door.lock'), distance = 2.2, canInteract = lives, onSelect = function() Call('lock', mine.id) end },
            { name = 'eg-housing:let', icon = 'fa-solid fa-person-walking-arrow-right', label = locale('door.let_in'), distance = 2.2, canInteract = function() return Bell ~= nil and GetGameTimer() - Bell.at < 120000 end, onSelect = function()
                local source = Bell and Bell.source
                Bell = nil
                if source then Call('let', source) end
            end },
        },
    })
    if home.visit then UI('visit', { label = home.label, seconds = home.visit, preview = home.preview }) end
    Fade(false)
    moving = false

    CreateThread(function()
        local tick = 0
        while home == mine do
            Wait(500)
            tick = tick + 1
            if tick % 40 == 0 then window() end
            if home == mine and not moving then
                local me = GetEntityCoords(cache.ped)
                local b = mine.data.bounds
                local x, y, z = me.x - mine.origin.x, me.y - mine.origin.y, me.z - mine.origin.z
                -- Fell out or got pushed through a wall
                if mine.data.fixed then
                    -- the game's own walls
                elseif z < -1.5 and z > -60.0 or (x < b[1] - 1.5 or y < b[2] - 1.5 or x > b[3] + 1.5 or y > b[4] + 1.5) and math.abs(z) < 60.0 and #(me - mine.origin) < 80.0 then
                    Teleport(Inside(spawn.x, spawn.y, 1.0), spawn.h)
                end
                if tick % 20 == 0 then NetworkOverrideClockTime(config.light.hour, config.light.minute, 0) end
            end
        end
    end)
    return true
end

EnterWith = enterWith

function EnterHome(id, mode)
    if moving or home then return end
    local result = lib.callback.await('eg-housing:enter', false, id, mode)
    if not result or not result.ok then return Toast(result and result.message or locale('error.retry')) end
    Invited = nil
    lib.requestAnimDict('anim@heists@keycard@')
    TaskPlayAnim(cache.ped, 'anim@heists@keycard@', 'exit', 8.0, 8.0, 700, 48, 0.0, false, false, false)
    enterWith(result)
end

function PreviewInterior(interior, spot)
    if moving or home then return false end
    local result = lib.callback.await('eg-housing:preview', false, interior, spot)
    if not result or not result.ok then Toast(result and result.message or locale('error.retry')) return false end
    return enterWith(result)
end

local function outside(door)
    if home and home.watch then
        door = nil -- never went anywhere
        FreezeEntityPosition(cache.ped, false)
    end
    clear()
    sky(false)
    if door then
        local at = Ground(vec3(door.x, door.y, door.z + 0.5))
        Teleport(vec3(at.x, at.y, at.z + 1.0), door.h)
        local limit = GetGameTimer() + 5000
        while not HasCollisionLoadedAroundEntity(cache.ped) and GetGameTimer() < limit do Wait(50) end
    end
end

function LeaveHome()
    if not home or moving then return end
    moving = true
    StopUsing()
    StopPlacing()
    Fade(true)
    local door = home.door
    lib.callback.await('eg-housing:leave', false)
    outside(door)
    Fade(false)
    moving = false
end

-- The server puts someone out. there: already somewhere else, only clean up
RegisterNetEvent('eg-housing:out', function(there)
    if not home then return end
    StopUsing()
    StopPlacing()
    if there then clear() return sky(false) end
    moving = true
    Fade(true, 200)
    outside(home.door)
    Fade(false)
    moving = false
end)

-- Logged out at home: wakes up at home
RegisterNetEvent('eg-housing:wake', function(result)
    if result.ok then return enterWith(result) end
    if result.door then Teleport(vec3(result.door.x, result.door.y, result.door.z + 1.0), result.door.h) end
end)

RegisterNetEvent('eg-housing:bell', function(source, name, chime)
    Bell = { source = source, at = GetGameTimer() }
    UI('sound', { name = 'bell', kind = chime or 1, volume = 0.8 })
    Toast(name)
end)

-- ---- First home of a new character ----

local starting = false
-- finish is only there when the framework waits for the character to be put somewhere
Bridge.onNew(function(finish)
    if starting then return end
    starting = true
    if not finish then
        Wait(5000)
        local result = lib.callback.await('eg-housing:starter', false, true)
        starting = false
        if result and result.ok then
            Toast(locale('starter.welcome', result.label), true)
            SetNewWaypoint(result.door.x, result.door.y)
        end
        return
    end
    Fade(true, 500)
    local result = lib.callback.await('eg-housing:starter', false)
    local at = config.starter and config.starter.at or vec4(-1035.71, -2731.87, 12.86, 0.0)
    FreezeEntityPosition(cache.ped, false)
    Teleport(vec3(at.x, at.y, at.z + 1.0), at.w)
    RenderScriptCams(false, false, 0, true, true)
    finish()
    DisplayRadar(true)
    if result and result.ok then enterWith(result, true) else Fade(false) end
    starting = false
    if result and result.ok then
        Wait(400)
        Bridge.firstClothes()
        Toast(locale('starter.welcome', result.label), true)
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= cache.resource or not home then return end
    local door = home.door
    Bridge.weather(false)
    SetEntityCoordsNoOffset(cache.ped, door.x, door.y, door.z + 1.0, false, false, false)
    DoScreenFadeIn(0)
end)
