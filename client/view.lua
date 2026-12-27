-- The view from the windows. The pictures come from the game itself (commands.view in config.lua). Without them, and when the residents want it, the blinds are down.
local config = require 'shared.settings'
local windows = require 'data.windows'
local TXD = 'eg_housing_view'
local have = {}
for _, name in ipairs(json.decode(LoadResourceFile(cache.resource, 'html/view/list.json') or '[]') or {}) do have[name] = true end

local where = {}
for name, view in pairs(config.views) do for _, zone in ipairs(view.zones or {}) do where[zone] = name end end

-- Half of the picture, one meter in front of the eye
local FOV = 72.0
local TALL = math.tan(math.rad(FOV / 2))
local WIDE = TALL * 16 / 9

local txd
local loaded = {}
local function texture(name)
    if loaded[name] == nil then
        txd = txd or CreateRuntimeTxd(TXD)
        local ok, result = pcall(CreateRuntimeTextureFromImage, txd, name, ('html/view/%s.jpg'):format(name))
        loaded[name] = ok and result ~= nil and result ~= 0
    end
    return loaded[name] and name
end

local function hourNow()
    return Bridge.hour()
end

---@return string? name, number light
local function picture(home)
    local hour = hourNow()
    local part = (hour >= 8 and hour < 18) and 'day' or (hour >= 6 and hour < 20) and 'dusk' or 'night'
    if not home.scene.blinds then
        local place = Homes[home.id] and where[Homes[home.id].zone] or 'city'
        for _, name in ipairs({ ('%s_%s'):format(place, part), 'city_' .. part }) do if have[name] and texture(name) then return name, 255 end end
    end
    return texture('blinds'), part == 'day' and 235 or part == 'dusk' and 170 or 92
end

RegisterNetEvent('eg-housing:blinds', function(id, on)
    local home = InHome()
    if home and home.id == id then home.scene.blinds = on end
end)

local function quad(p, light, name, uv)
    local function triangle(a, b, c)
        DrawTexturedPoly(p[a].x, p[a].y, p[a].z, p[b].x, p[b].y, p[b].z, p[c].x, p[c].y, p[c].z, light, light, light, 255, TXD, name, uv[a][1], uv[a][2], 1.0, uv[b][1], uv[b][2], 1.0, uv[c][1], uv[c][2], 1.0)
    end
    triangle(1, 2, 3) triangle(1, 3, 4) triangle(3, 2, 1) triangle(4, 3, 1)
end

local FLAT = { { 0.0, 1.0 }, { 1.0, 1.0 }, { 1.0, 0.0 }, { 0.0, 0.0 } }

CreateThread(function()
    local name, light, checked = nil, 255, 0
    while true do
        local home = InHome()
        local list = home and windows[home.interior]
        if list and #list > 0 then
            if GetGameTimer() - checked > 1000 then
                checked = GetGameTimer()
                name, light = picture(home)
            end
            local eye, o = GetFinalRenderedCamCoord(), home.origin
            for i = 1, name and #list or 0 do
                local w = list[i]
                -- w: axis of the wall, place, from, to, bottom, top, direction out
                local x = w[1] == 'x'
                local a = x and vec3(o.x + w[2], o.y + w[3], o.z + w[5]) or vec3(o.x + w[3], o.y + w[2], o.z + w[5])
                local b = x and vec3(o.x + w[2], o.y + w[4], o.z + w[5]) or vec3(o.x + w[4], o.y + w[2], o.z + w[5])
                local up = vec3(0.0, 0.0, w[6] - w[5])
                local away = (x and a.x - eye.x or a.y - eye.y) * w[7]
                if away > 0.02 then -- only from the inside
                    local p = { a, b, b + up, a + up }
                    if name == 'blinds' then
                        quad(p, light, name, FLAT)
                    else
                        -- The picture is as far away as the horizon: what is seen depends only on the direction of the look
                        local side, high, reach = {}, {}, away
                        for k = 1, 4 do
                            side[k] = x and (p[k].y - eye.y) * -w[7] or (p[k].x - eye.x) * w[7]
                            high[k] = p[k].z - eye.z
                            reach = math.max(reach, math.abs(side[k]) / (WIDE * 0.985), math.abs(high[k]) / (TALL * 0.985))
                        end
                        local uv = {}
                        for k = 1, 4 do uv[k] = { 0.5 + side[k] / reach / (2 * WIDE), 0.5 - high[k] / reach / (2 * TALL) } end
                        quad(p, light, name, uv)
                    end
                end
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

-- ---- Taking the pictures ----

local answer
RegisterNUICallback('scene', function(data, cb) cb('ok') if answer then answer:resolve(data.image or false) end end)

local function take(name, width, height, kind)
    answer = promise.new()
    UI('scene', { width = width, height = height, kind = kind })
    local image
    CreateThread(function() image = Citizen.Await(answer) end)
    local limit = GetGameTimer() + 5000
    while image == nil and GetGameTimer() < limit do HideHudAndRadarThisFrame() Wait(0) end
    answer = nil
    if image then SendPicture('eg-housing:scene', name, image) end
    return image and 1 or 0
end

local function settle(time)
    local till = GetGameTimer() + time
    while GetGameTimer() < till do HideHudAndRadarThisFrame() DisableAllControlActions(0) Wait(0) end
end

-- Goes up until nothing stands right in front of the camera
local function clear(from, to)
    local ahead = (to - from) / #(to - from) * 45.0
    for _ = 1, 12 do
        local _, hit = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, from.x + ahead.x, from.y + ahead.y, from.z + ahead.z, 1 + 16, 0, 7))
        local _, roof = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, from.x, from.y, from.z + 60.0, 1 + 16, 0, 7))
        if hit ~= 1 and hit ~= true and roof ~= 1 and roof ~= true then break end
        from = from + vec3(0.0, 0.0, 9.0)
    end
    return from
end

RegisterNetEvent('eg-housing:scenes', function()
    if InHome() or Building() or PageOpen() or cache.vehicle then return Toast(locale('photo.outside')) end
    local ped, back, heading = cache.ped, GetEntityCoords(cache.ped), GetEntityHeading(cache.ped)
    Fade(true)
    LocalPlayer.state:set('laMenu', true, false)
    Bridge.weather(true)
    FreezeEntityPosition(ped, true)
    SetEntityVisible(ped, false, false)
    SetEntityCollision(ped, false, false)
    NetworkOverrideClockMillisecondsPerGameMinute(99999999)
    SetWeatherTypeNowPersist('EXTRASUNNY')
    local camera, done = CreateCam('DEFAULT_SCRIPTED_CAMERA', true), 0
    RenderScriptCams(true, false, 0, true, false)
    for name, view in pairs(config.views) do
        SetEntityCoordsNoOffset(ped, view.from.x, view.from.y, view.from.z, false, false, false)
        SetFocusPosAndVel(view.from.x, view.from.y, view.from.z, 0.0, 0.0, 0.0)
        NetworkOverrideClockTime(11, 0, 0)
        settle(5000)
        local from = clear(view.from, view.to)
        SetCamCoord(camera, from.x, from.y, from.z)
        -- Level, like someone who looks out of a window
        PointCamAtCoord(camera, view.to.x, view.to.y, from.z - 0.5)
        SetCamFov(camera, FOV)
        Fade(false, 100)
        settle(3500)
        for _, time in ipairs({ { 'day', 11 }, { 'dusk', 19 }, { 'night', 23 } }) do
            NetworkOverrideClockTime(time[2], time[1] == 'dusk' and 40 or 0, 0)
            settle(1800)
            done = done + take(('%s_%s'):format(name, time[1]), 1280, 720, 'jpeg')
        end
        Fade(true, 200)
    end
    ClearFocus()
    -- And the game's own apartments, for the lists
    NetworkOverrideClockTime(22, 0, 0)
    for i, interior in ipairs(Interiors) do
        if interior.fixed then
            local corner, room = vec3(interior.fixed[1], interior.fixed[2], interior.fixed[3]), interior.rooms[1]
            local at = corner + vec3(interior.spawn.x, interior.spawn.y, 1.0)
            SetEntityCoordsNoOffset(ped, at.x, at.y, at.z, false, false, false)
            local eye, to = at + vec3(0.0, 0.0, 0.75), corner + vec3(room[1] + room[3] / 2, room[2] + room[4] / 2, 1.1)
            SetCamCoord(camera, eye.x, eye.y, eye.z)
            PointCamAtCoord(camera, to.x, to.y, to.z)
            SetCamFov(camera, 74.0)
            settle(3500)
            Fade(false, 100)
            settle(800)
            done = done + take(('home_%d'):format(i), 960, 540, 'webp')
            Fade(true, 200)
        end
    end
    RenderScriptCams(false, false, 0, true, false)
    DestroyCam(camera, false)
    SetEntityCollision(ped, true, true)
    SetEntityCoordsNoOffset(ped, back.x, back.y, back.z, false, false, false)
    SetEntityHeading(ped, heading)
    SetEntityVisible(ped, true, false)
    ClearWeatherTypePersist()
    Bridge.weather(false)
    LocalPlayer.state:set('laMenu', nil, false)
    local limit = GetGameTimer() + 8000
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < limit do Wait(50) end
    FreezeEntityPosition(ped, false)
    Fade(false)
    Toast(locale('photo.scenes_done', done), true)
end)
