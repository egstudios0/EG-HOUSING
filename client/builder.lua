-- The agent's tool: lot, door, garages, interior, price. Everything happens in front of the building.
local config = require 'shared.settings'
local draft             -- the home being built
local step = 0
local running = false

function Building() return draft ~= nil end

local function camRay(range)
    local rotation, from = GetFinalRenderedCamRot(2), GetFinalRenderedCamCoord()
    local yaw, pitch = math.rad(rotation.z), math.rad(rotation.x)
    local to = from + vec3(-math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch)) * range
    local _, hit, at = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1, cache.ped, 7))
    return (hit == 1 or hit == true) and at or nil
end

local function crossing(a, b, c, d)
    local function side(p, q, r) return (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x) end
    return side(a, b, c) * side(a, b, d) < 0 and side(c, d, a) * side(c, d, b) < 0
end

local function meters(area)
    local sum, round, j = 0.0, 0.0, #area
    for i = 1, #area do
        sum = sum + (area[j].x * area[i].y - area[i].x * area[j].y)
        round = round + #(vec3(area[j].x, area[j].y, 0.0) - vec3(area[i].x, area[i].y, 0.0))
        j = i
    end
    return math.abs(sum) / 2, round
end

local function crossed(area)
    for i = 1, #area do
        for j = i + 2, #area do
            if not (i == 1 and j == #area) and crossing(area[i], area[i % #area + 1], area[j], area[j % #area + 1]) then return true end
        end
    end
    return false
end

local function wall(a, b, red)
    local r, g, bl = red and 255 or 53, red and 80 or 196, red and 76 or 141
    local up = vec3(0.0, 0.0, 4.0)
    local low = vec3(0.0, 0.0, -0.4)
    local p, q, s, t = a + low, b + low, b + up, a + up
    DrawPoly(p.x, p.y, p.z, q.x, q.y, q.z, s.x, s.y, s.z, r, g, bl, 70)
    DrawPoly(p.x, p.y, p.z, s.x, s.y, s.z, t.x, t.y, t.z, r, g, bl, 70)
    DrawPoly(q.x, q.y, q.z, p.x, p.y, p.z, s.x, s.y, s.z, r, g, bl, 70)
    DrawPoly(s.x, s.y, s.z, p.x, p.y, p.z, t.x, t.y, t.z, r, g, bl, 70)
    DrawLine(t.x, t.y, t.z, s.x, s.y, s.z, r, g, bl, 255)
end

local function panel(data)
    data.step = step
    UI('builder', data)
end

local function quiet()
    for _, control in ipairs({ 24, 25, 37, 44, 45, 38, 140, 141, 142, 257, 263, 177, 199, 200, 202, 201, 191, 23, 75, 14, 15, 16, 17 }) do DisableControlAction(0, control, true) end
end
local function pressed(control) return IsDisabledControlJustPressed(0, control) end
local CLICK, UNDO, LEFT, RIGHT, ENTER, BACK, NEXT = 24, 25, 44, 38, 191, 177, 37

-- ---- 1. The lot, from above ----

local function lot()
    local me = GetEntityCoords(cache.ped)
    local camera = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    local at, yaw, pitch = vec3(me.x, me.y, me.z + 24.0), GetEntityHeading(cache.ped), -62.0
    SetCamCoord(camera, at.x, at.y, at.z)
    SetCamRot(camera, pitch, 0.0, yaw, 2)
    SetCamFov(camera, 55.0)
    RenderScriptCams(true, true, 700, true, false)
    FreezeEntityPosition(cache.ped, true)
    local area, result, shown = {}, nil, -1
    for i, corner in ipairs(draft.area or {}) do area[i] = vec3(corner.x, corner.y, corner.z) end
    local first = #area > 0
    while running and not result do
        DisableAllControlActions(0)
        EnableControlAction(0, 249, true)
        local delta = GetFrameTime()
        yaw = yaw - GetDisabledControlNormal(0, 1) * 6.0
        pitch = math.max(-89.0, math.min(-15.0, pitch - GetDisabledControlNormal(0, 2) * 5.0))
        local speed = (IsDisabledControlPressed(0, 21) and 26.0 or 11.0) * delta
        local a = math.rad(yaw)
        local x = (IsDisabledControlPressed(0, 35) and 1 or 0) - (IsDisabledControlPressed(0, 34) and 1 or 0)
        local y = (IsDisabledControlPressed(0, 32) and 1 or 0) - (IsDisabledControlPressed(0, 33) and 1 or 0)
        local z = (IsDisabledControlPressed(0, 22) and 1 or 0) - (IsDisabledControlPressed(0, 36) and 1 or 0)
        at = at + vec3(math.cos(a) * x - math.sin(a) * y, math.sin(a) * x + math.cos(a) * y, z) * speed
        local flat = vec3(at.x - me.x, at.y - me.y, 0.0)
        if #flat > 90.0 then at = vec3(me.x + flat.x * 90.0 / #flat, me.y + flat.y * 90.0 / #flat, at.z) end
        at = vec3(at.x, at.y, math.max(me.z + 3.0, math.min(me.z + 60.0, at.z)))
        SetCamCoord(camera, at.x, at.y, at.z)
        SetCamRot(camera, pitch, 0.0, yaw, 2)
        SetFocusPosAndVel(at.x, at.y, at.z, 0.0, 0.0, 0.0)

        local aim = camRay(160.0)
        local red = #area > 2 and crossed(area)
        for i = 1, #area do
            if area[i + 1] or #area > 2 then wall(area[i], area[i % #area + 1], red) end
            DrawMarker(28, area[i].x, area[i].y, area[i].z + 0.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.22, 0.22, 0.22, 255, 255, 255, 220, false, false, 2, false, nil, nil, false)
        end
        if aim then
            DrawMarker(28, aim.x, aim.y, aim.z + 0.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3, 0.3, 0.3, 53, 196, 141, 220, false, false, 2, false, nil, nil, false)
            if #area > 0 then DrawLine(area[#area].x, area[#area].y, area[#area].z + 0.3, aim.x, aim.y, aim.z + 0.3, 255, 255, 255, 255) end
        end
        if pressed(CLICK) and aim and #area < config.corners.max then
            area[#area + 1] = aim
            PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
        elseif pressed(UNDO) and #area > 0 then
            area[#area] = nil
        elseif pressed(ENTER) or pressed(201) then
            local size = #area > 2 and meters(area) or 0
            if #area < config.corners.min then Toast(locale('build.bad_area'))
            elseif red then Toast(locale('build.crossed'))
            elseif size < config.size.min or size > config.size.max then Toast(locale('build.bad_size', config.size.min, config.size.max))
            else result = 'next' end
        elseif pressed(BACK) or pressed(200) then
            result = 'stop'
        end
        if shown ~= #area or first then
            first, shown = false, #area
            local size, round = 0, 0
            if #area > 2 then size, round = meters(area) end
            panel({ corners = #area, size = math.floor(size + 0.5), round = math.floor(round + 0.5), bad = red })
        end
        Wait(0)
    end
    ClearFocus()
    RenderScriptCams(false, true, 500, true, false)
    DestroyCam(camera, false)
    FreezeEntityPosition(cache.ped, false)
    draft.area = {}
    for i, corner in ipairs(area) do draft.area[i] = { x = corner.x, y = corner.y, z = corner.z } end
    return result or 'stop'
end

-- ---- 2. and 3.: a see-through person or car is put down ----

local function ghostPed()
    local hash = LoadModel(GetEntityModel(cache.ped))
    local ped = CreatePed(4, hash, 0.0, 0.0, 0.0, 0.0, false, false)
    FreezeEntityPosition(ped, true)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityCollision(ped, false, false)
    SetEntityAlpha(ped, 170, false)
    ClonePedToTarget(cache.ped, ped)
    return ped
end

local CARS = { 'asea', 'baller2', 'bison' }
local function ghostCar(which)
    local hash = LoadModel(CARS[which])
    if not hash then return end
    local car = CreateVehicle(hash, 0.0, 0.0, 0.0, 0.0, false, false)
    SetModelAsNoLongerNeeded(hash)
    FreezeEntityPosition(car, true)
    SetEntityCollision(car, false, false)
    SetEntityAlpha(car, 170, false)
    SetVehicleDoorsLocked(car, 2)
    return car
end

local function outlined(entity, good)
    SetEntityDrawOutline(entity, true)
    SetEntityDrawOutlineColor(good and 53 or 255, good and 196 or 107, good and 141 or 102, 255)
end

local function gap(area, x, y)
    local within, best, j = false, math.huge, #area
    for i = 1, #area do
        local a, b = area[i], area[j]
        if (a.y > y) ~= (b.y > y) and x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x then within = not within end
        local dx, dy = b.x - a.x, b.y - a.y
        local t = math.max(0.0, math.min(1.0, ((x - a.x) * dx + (y - a.y) * dy) / math.max(0.001, dx * dx + dy * dy)))
        best = math.min(best, math.sqrt((x - a.x - dx * t) ^ 2 + (y - a.y - dy * t) ^ 2))
        j = i
    end
    return within and 0.0 or best
end

local function clearBox(at, h, size)
    local test = StartShapeTestBox(at.x, at.y, at.z + size.z / 2 + 0.35, size.x, size.y, size.z, 0.0, 0.0, h, 2, 1 + 16, cache.ped, 4)
    local status, hit = GetShapeTestResult(test)
    local limit = GetGameTimer() + 200
    while status == 1 and GetGameTimer() < limit do Wait(0) status, hit = GetShapeTestResult(test) end
    return not (hit == 1 or hit == true)
end

local function doorStep()
    local ghost = ghostPed()
    local h = draft.door and draft.door.h or (GetEntityHeading(cache.ped) + 180.0) % 360.0
    local result, good, at
    panel({ heading = math.floor(h) })
    while running and not result do
        quiet()
        at = camRay(25.0)
        if IsDisabledControlPressed(0, LEFT) then h = (h + 90.0 * GetFrameTime()) % 360.0 end
        if IsDisabledControlPressed(0, RIGHT) then h = (h - 90.0 * GetFrameTime()) % 360.0 end
        for i = 1, #draft.area do local a, b = draft.area[i], draft.area[i % #draft.area + 1] wall(vec3(a.x, a.y, a.z), vec3(b.x, b.y, b.z)) end
        if at then
            good = gap(draft.area, at.x, at.y) <= 2.0
            SetEntityCoordsNoOffset(ghost, at.x, at.y, at.z + 1.0, false, false, false)
            SetEntityHeading(ghost, h)
            outlined(ghost, good)
        end
        if pressed(CLICK) and at then
            if not good then Toast(locale('build.bad_door'))
            elseif not clearBox(at, h, vec3(0.5, 0.5, 1.5)) then Toast(locale('build.door_blocked'))
            else
                draft.door = { x = at.x, y = at.y, z = at.z, h = h }
                result = 'next'
            end
        elseif pressed(BACK) then result = 'back' end
        Wait(0)
    end
    DeleteEntity(ghost)
    return result or 'stop'
end

local function garageStep()
    draft.garages = draft.garages or {}
    local parked, which = {}, 1
    local ghost = ghostCar(which)
    local h, result = draft.door.h, nil
    local function rebuild()
        for _, car in ipairs(parked) do DeleteEntity(car) end
        parked = {}
        for i, spot in ipairs(draft.garages) do
            local car = ghostCar(1)
            if car then
                SetEntityCoordsNoOffset(car, spot.x, spot.y, spot.z, false, false, false)
                SetEntityHeading(car, spot.h)
                parked[i] = car
            end
        end
        panel({ garages = #draft.garages, most = config.garages, car = CARS[which] })
    end
    rebuild()
    while running and not result do
        quiet()
        local at = camRay(35.0)
        if IsDisabledControlPressed(0, LEFT) then h = (h + 90.0 * GetFrameTime()) % 360.0 end
        if IsDisabledControlPressed(0, RIGHT) then h = (h - 90.0 * GetFrameTime()) % 360.0 end
        for i = 1, #draft.area do local a, b = draft.area[i], draft.area[i % #draft.area + 1] wall(vec3(a.x, a.y, a.z), vec3(b.x, b.y, b.z)) end
        local full = #draft.garages >= config.garages
        local good, low, high
        if ghost then
            low, high = GetModelDimensions(GetEntityModel(ghost))
            SetEntityVisible(ghost, at ~= nil and not full, false)
            if at then
                good = gap(draft.area, at.x, at.y) <= 12.0
                SetEntityCoordsNoOffset(ghost, at.x, at.y, at.z - low.z, false, false, false)
                SetEntityHeading(ghost, h)
                outlined(ghost, good)
            end
        end
        if pressed(CLICK) and at and ghost and not full then
            if not good then Toast(locale('build.bad_garage'))
            elseif not clearBox(at, h, vec3(high.x - low.x, high.y - low.y, 1.2)) then Toast(locale('build.car_blocked'))
            else
                draft.garages[#draft.garages + 1] = { x = at.x, y = at.y, z = at.z - low.z, h = h }
                rebuild()
            end
        elseif pressed(UNDO) and #draft.garages > 0 then
            draft.garages[#draft.garages] = nil
            rebuild()
        elseif pressed(NEXT) then
            which = which % #CARS + 1
            if ghost then DeleteEntity(ghost) end
            ghost = ghostCar(which)
            rebuild()
        elseif pressed(ENTER) or pressed(201) then result = 'next'
        elseif pressed(BACK) then result = 'back' end
        Wait(0)
    end
    for _, car in ipairs(parked) do DeleteEntity(car) end
    if ghost then DeleteEntity(ghost) end
    return result or 'stop'
end

-- A dry and empty place under the door
local function findSpot()
    local door = draft.door
    local function good(x, y, z)
        for _, off in ipairs({ { 0, 0 }, { 10, 8 }, { -10, 8 }, { 10, -8 }, { -10, -8 } }) do
            local water, level = GetWaterHeightNoWaves(x + off[1], y + off[2], door.z + 5.0)
            if water and level > z - 2.0 then return false end
        end
        return clearBox(vec3(x, y, z), 0.0, vec3(17.0, 13.0, 4.5))
    end
    for ring = 0, 12 do
        for _, depth in ipairs({ config.depth, config.depth * 1.2, config.depth * 1.4 }) do
            for turn = 0, ring == 0 and 0 or 7 do
                local a = turn * math.pi / 4
                local x, y, z = door.x + math.cos(a) * ring * 30.0, door.y + math.sin(a) * ring * 30.0, door.z - depth
                if good(x, y, z) then return { x = x, y = y, z = z } end
            end
        end
        Wait(0)
    end
end

-- ---- 4. to 6. on the page ----

local answer
local function pageStep()
    draft.spot = draft.spot or findSpot()
    if not draft.spot then Toast(locale('build.no_spot')) return 'back' end
    local street = GetStreetNameFromHashKey((GetStreetNameAtCoord(draft.door.x, draft.door.y, draft.door.z)))
    draft.zone = GetNameOfZone(draft.door.x, draft.door.y, draft.door.z)
    draft.label = draft.label or ('%d %s'):format(100 + math.floor(math.abs(draft.door.x * 7 + draft.door.y * 3)) % 1900, street)
    answer = nil
    Focus(true)
    local list = {}
    for i, interior in ipairs(Interiors) do list[i] = { id = i, name = interior.name, area = interior.area, layout = interior.layout, class = interior.class, items = config.class[interior.class].items, weight = config.class[interior.class].weight / 1000 } end
    panel({
        interiors = list, draft = { label = draft.label, interior = draft.interior, price = draft.price, sale = draft.sale, lease = draft.lease, garages = #draft.garages }, haggle = config.price.haggle, rate = config.rent.rate, tax = config.bills.tax, commission = config.commission,
        zone = GetLabelText(draft.zone) ~= 'NULL' and GetLabelText(draft.zone) or draft.zone, publish = AgentAllowed(config.grade.publish), live = draft.live, meter = config.price.meter, garage = config.price.garage,
    })
    while running and not answer do Wait(50) end
    Focus(false)
    return answer or 'stop'
end

RegisterNUICallback('quote', function(data, cb)
    cb(draft and lib.callback.await('eg-housing:quote', false, data.interior, draft.zone, #draft.garages) or {})
end)

RegisterNUICallback('build', function(data, cb)
    cb('ok')
    if not draft then return end
    if data.draft then for _, key in ipairs({ 'label', 'interior', 'price', 'sale', 'lease' }) do draft[key] = data.draft[key] end end
    if data.action == 'back' then answer = 'back'
    elseif data.action == 'stop' then answer = 'stop'
    elseif data.action == 'preview' then answer = 'preview'
    elseif data.action == 'save' or data.action == 'publish' then
        local result = Call('save', draft, data.action == 'publish')
        if result.ok then answer = 'done' end
    end
end)

function StartBuilding(old)
    if running then return end
    if cache.vehicle or InHome() then return Toast(locale('build.on_foot')) end
    if not AgentAllowed(config.grade.build) then return Toast(locale('error.not_agent')) end
    if old and #(GetEntityCoords(cache.ped) - vec3(old.door.x, old.door.y, old.door.z)) > 80.0 then
        SetNewWaypoint(old.door.x, old.door.y)
        return Toast(locale('build.go_there'))
    end
    running = true
    draft = old and { id = old.id, label = old.label, area = old.area, door = old.door, garages = old.garages, interior = old.interior, price = old.price, sale = old.sale, lease = old.lease, live = old.status == 'live' } or { sale = true, lease = true }
    step = 1
    LocalPlayer.state:set('laMenu', true, false)
    CreateThread(function()
        local steps = { lot, doorStep, garageStep, pageStep }
        while running do
            local ok, result = pcall(steps[step])
            if not ok then
                lib.print.error(result)
                result = 'stop'
            end
            if step < 3 and result == 'next' then draft.spot = nil end
            if result == 'next' then step = step + 1
            elseif result == 'back' then step = math.max(1, step - 1) draft.spot = nil
            elseif result == 'preview' then
                UI('builder')
                if PreviewInterior(draft.interior, draft.spot) then
                    while InHome() do Wait(200) end
                    LocalPlayer.state:set('laMenu', true, false)
                end
            else break end
            Wait(150)
        end
        running, draft, step = false, nil, 0
        UI('builder')
        Focus(false)
    end)
end

AddEventHandler('onResourceStop', function(resource) if resource == cache.resource then running = false end end)
