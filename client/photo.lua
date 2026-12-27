-- Takes the store's pictures of the game's own furniture. Started by an admin, see commands.photo in config.lua.
local busy = false

-- A picture that was taken before is used by the store
local list = json.decode(LoadResourceFile(cache.resource, 'html/game/list.json') or '[]') or {}
for _, model in ipairs(list) do
    local item = Catalog.items[model]
    if item and item.source == 'game' then item.image = ('game/%s.webp'):format(model) end
end

local STAGE = vec3(-3200.0, -3200.0, 1200.0)    -- high above the sea, nothing else is near
local COLOR = { 62, 64, 72 }

local function backdrop(at, right, up, forward, far)
    local middle, w, h = at + forward * far, right * (far * 4.0), up * (far * 3.0)
    local a, b, c, d = middle - w - h, middle + w - h, middle + w + h, middle - w + h
    for _, t in ipairs({ { a, b, c }, { a, c, d }, { c, b, a }, { d, c, a } }) do
        DrawPoly(t[1].x, t[1].y, t[1].z, t[2].x, t[2].y, t[2].z, t[3].x, t[3].y, t[3].z, COLOR[1], COLOR[2], COLOR[3], 255)
    end
end

local answer
RegisterNUICallback('photo', function(data, cb)
    cb('ok')
    if answer then answer:resolve(data.image or false) end
end)

local function shoot(camera, model, flat)
    local hash = LoadModel(model)
    if not hash then return end
    local low, high = GetModelDimensions(hash)
    local size, middle = high - low, vec3((low.x + high.x) / 2, (low.y + high.y) / 2, (low.z + high.z) / 2)
    local object = CreateObjectNoOffset(hash, STAGE.x - middle.x, STAGE.y - middle.y, STAGE.z - middle.z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    FreezeEntityPosition(object, true)
    SetEntityLodDist(object, 1000)
    -- From the front left and a little above, far enough for the whole piece
    local yaw, pitch = math.rad(28.0), math.rad(flat and 48.0 or 16.0)
    local away = vec3(-math.sin(yaw) * math.cos(pitch), -math.cos(yaw) * math.cos(pitch), math.sin(pitch))
    local forward, right = away * -1.0, vec3(math.cos(yaw), -math.sin(yaw), 0.0)
    local up = vec3(right.y * forward.z - right.z * forward.y, right.z * forward.x - right.x * forward.z, right.x * forward.y - right.y * forward.x)
    -- Half of the picture the corners need, in both directions. The page keeps the middle 70 percent, without the texts in the corners
    local wide, tall = 0.0, 0.0
    for _, x in ipairs({ -0.5, 0.5 }) do
        for _, y in ipairs({ -0.5, 0.5 }) do
            for _, z in ipairs({ -0.5, 0.5 }) do
                local corner = vec3(size.x * x, size.y * y, size.z * z)
                wide = math.max(wide, math.abs(corner.x * right.x + corner.y * right.y + corner.z * right.z))
                tall = math.max(tall, math.abs(corner.x * up.x + corner.y * up.y + corner.z * up.z))
            end
        end
    end
    local gap = math.max(tall, wide * 9 / 16) * 1.14 / 0.7 / math.tan(math.rad(12.0)) + #size / 2
    local at = STAGE + away * gap
    SetCamCoord(camera, at.x, at.y, at.z)
    PointCamAtCoord(camera, STAGE.x, STAGE.y, STAGE.z)
    SetCamFov(camera, 24.0)
    SetCamNearClip(camera, 0.05)
    local lamp, side, reach = at + right * (gap * -0.35) + up * (gap * 0.45), at + right * (gap * 0.6), gap * 2.2
    local shown, asked = GetGameTimer(), false
    answer = promise.new()
    local image
    CreateThread(function() image = Citizen.Await(answer) end)
    while image == nil and GetGameTimer() - shown < 5000 do
        backdrop(STAGE, right, up, forward, math.max(1.0, #size))
        DrawLightWithRange(lamp.x, lamp.y, lamp.z, 255, 244, 226, reach, 2.2)
        DrawLightWithRange(side.x, side.y, side.z, 214, 226, 255, reach, 0.9)
        HideHudAndRadarThisFrame()
        DisableAllControlActions(0)
        EnableControlAction(0, 73, true)
        -- The textures and the soft edges need a moment
        if not asked and GetGameTimer() - shown > 650 then
            asked = true
            UI('photo', { model = model })
        end
        Wait(0)
    end
    answer = nil
    DeleteEntity(object)
    return image
end

RegisterNetEvent('eg-housing:photos', function(models)
    if busy or InHome() or Building() or PageOpen() then return Toast(locale('photo.outside')) end
    busy = true
    local ped, back, heading = cache.ped, GetEntityCoords(cache.ped), GetEntityHeading(cache.ped)
    Fade(true)
    LocalPlayer.state:set('laMenu', true, false)
    Bridge.weather(true)
    FreezeEntityPosition(ped, true)
    SetEntityVisible(ped, false, false)
    SetEntityCoordsNoOffset(ped, STAGE.x, STAGE.y - 60.0, STAGE.z, false, false, false)
    NetworkOverrideClockMillisecondsPerGameMinute(99999999)
    NetworkOverrideClockTime(13, 0, 0)
    SetWeatherTypeNowPersist('EXTRASUNNY')
    local camera = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    RenderScriptCams(true, false, 0, true, false)
    Wait(800)
    Fade(false)
    local done, stop = 0, false
    -- The very first picture comes out black while the page warms up, so it is taken twice
    for _, model in ipairs(models) do if IsModelInCdimage(joaat(model)) then shoot(camera, model) break end end
    for i, model in ipairs(models) do
        if IsModelInCdimage(joaat(model)) then
            UI('hint', { text = locale('photo.busy', i, #models) })
            local item = Catalog.items[model]
            local image = shoot(camera, model, item and item.flat)
            if image then
                SendPicture('eg-housing:photo', model, image)
                done = done + 1
            end
        end
        if IsControlPressed(0, 73) or IsEntityDead(ped) then stop = true break end
    end
    UI('hint')
    Fade(true)
    RenderScriptCams(false, false, 0, true, false)
    DestroyCam(camera, false)
    SetEntityCoordsNoOffset(ped, back.x, back.y, back.z, false, false, false)
    SetEntityHeading(ped, heading)
    SetEntityVisible(ped, true, false)
    ClearWeatherTypePersist()
    Bridge.weather(false)
    LocalPlayer.state:set('laMenu', nil, false)
    local limit = GetGameTimer() + 6000
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < limit do Wait(50) end
    FreezeEntityPosition(ped, false)
    Fade(false)
    busy = false
    -- The last pictures are still on their way
    Wait(3000)
    TriggerServerEvent('eg-housing:photosDone')
    Toast(locale(stop and 'photo.stopped' or 'photo.done', done), true)
end)
