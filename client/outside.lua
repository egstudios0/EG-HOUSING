-- Gifts, pictures of listings, the garage from the inside and the admin screen.
local config = require 'shared.settings'

RegisterNetEvent('eg-housing:giftAsk', function(label)
    local answer = lib.alertDialog({ header = locale('gift.title'), content = locale('gift.ask', label), centered = true, cancel = true, labels = { confirm = locale('gift.take'), cancel = locale('gift.refuse') } })
    Call('giftAnswer', answer == 'confirm')
end)

RegisterNetEvent('eg-housing:admin', function(list) OpenAdmin(list) end)

-- ---- Picture of a listing: the agent looks at the home and presses E ----

local snap
RegisterNUICallback('snap', function(data, cb) cb('ok') if snap then snap:resolve(data.image or false) end end)
function TakeListingPhoto(id)
    local home = Homes[id]
    LocalPlayer.state:set('laMenu', true, false)
    UI('hint', { text = locale('photo.listing_help') })
    local taken
    while not IsEntityDead(cache.ped) and #(GetEntityCoords(cache.ped) - vec3(home.door.x, home.door.y, home.door.z)) < 50.0 do
        HideHudAndRadarThisFrame()
        DisableControlAction(0, 73, true)
        DisableControlAction(0, 38, true)
        if IsDisabledControlJustPressed(0, 73) then break end
        if IsDisabledControlJustPressed(0, 38) then taken = true break end
        Wait(0)
    end
    UI('hint')
    if taken then
        SetEntityVisible(cache.ped, false, false)
        local till = GetGameTimer() + 400
        while GetGameTimer() < till do HideHudAndRadarThisFrame() Wait(0) end
        snap = promise.new()
        UI('snap')
        local image
        CreateThread(function() image = Citizen.Await(snap) end)
        till = GetGameTimer() + 4000
        while image == nil and GetGameTimer() < till do HideHudAndRadarThisFrame() Wait(0) end
        snap = nil
        SetEntityVisible(cache.ped, true, false)
        if image then
            PlaySoundFrontend(-1, 'Camera_Shoot', 'Phone_Soundset_Franklin', true)
            SendPicture('eg-housing:listingPhoto', id, image)
        end
    end
    LocalPlayer.state:set('laMenu', nil, false)
end

-- ---- Inside the garage: the cars that stand there ----

local HALL = { at = vec4(206.50, -999.20, -99.00, 90.0), cars = { vec4(193.0, -1004.1, -99.6, 180.0), vec4(197.4, -1004.1, -99.6, 180.0), vec4(201.8, -1004.1, -99.6, 180.0), vec4(193.0, -997.1, -99.6, 0.0), vec4(197.4, -997.1, -99.6, 0.0), vec4(201.8, -997.1, -99.6, 0.0) } }
local hall

local function closeHall()
    if not hall then return end
    for _, car in ipairs(hall.cars) do if DoesEntityExist(car) then DeleteEntity(car) end end
    Target.removeZone(hall.zone)
    hall = nil
end

-- Getting into a car drives it out
local function driveOut(car)
    if not hall or hall.busy then return end
    local mine = hall
    mine.busy = true
    Fade(true)
    lib.callback.await('eg-housing:garageOut', false)
    closeHall()
    local vehicle
    for i, spot in ipairs(mine.spots) do
        -- Beside the spot, the server wants the driver close to it
        local side = math.rad(spot.h)
        Teleport(vec3(spot.x + math.cos(side) * 2.2, spot.y + math.sin(side) * 2.2, spot.z + 0.6), spot.h)
        local limit = GetGameTimer() + 5000
        while not HasCollisionLoadedAroundEntity(cache.ped) and GetGameTimer() < limit do Wait(50) end
        Wait(700)
        vehicle = Bridge.takeCar(mine.name, car.id, i)
        if vehicle then break end
    end
    if vehicle then
        TaskWarpPedIntoVehicle(cache.ped, vehicle, -1)
        SetVehicleEngineOn(vehicle, true, true, false)
    else
        Toast(locale('garage.blocked'))
    end
    Wait(300)
    Fade(false)
end

local function leaveHall()
    if not hall or hall.busy then return end
    local door = hall.door
    Fade(true)
    lib.callback.await('eg-housing:garageOut', false)
    closeHall()
    local at = Ground(vec3(door.x, door.y, door.z + 0.5))
    Teleport(vec3(at.x, at.y, at.z + 1.0), door.h)
    Wait(300)
    Fade(false)
end

function WalkIntoGarage(id)
    if hall or InHome() then return end
    local result = Call('garageIn', id)
    if not result.ok then return end
    hall = { door = result.door, cars = {}, spots = result.spots, name = result.name, list = {} }
    Fade(true)
    FreezeEntityPosition(cache.ped, true)
    Teleport(vec3(HALL.at.x, HALL.at.y, HALL.at.z), HALL.at.w)
    local limit = GetGameTimer() + 8000
    while not HasCollisionLoadedAroundEntity(cache.ped) and GetGameTimer() < limit do Wait(50) end
    for i, spot in ipairs(HALL.cars) do
        local data = result.cars[i]
        local hash = data and data.model and LoadModel(data.model)
        if hash then
            local car = CreateVehicle(hash, spot.x, spot.y, spot.z, spot.w, false, false)
            SetModelAsNoLongerNeeded(hash)
            if data.props then pcall(lib.setVehicleProperties, car, data.props) end
            SetVehicleOnGroundProperly(car)
            SetVehicleDoorsLocked(car, 2)
            FreezeEntityPosition(car, true)
            hall.cars[#hall.cars + 1] = car
            hall.list[car] = data
        end
    end
    hall.zone = Target.zone({ coords = vec3(HALL.at.x, HALL.at.y, HALL.at.z), radius = 1.3, drawSprite = true, options = { { name = 'eg-housing:garageOut', icon = 'fa-solid fa-door-open', label = locale('garage.leave'), distance = 2.5, onSelect = leaveHall } } })
    FreezeEntityPosition(cache.ped, false)
    Fade(false)
    local mine = hall
    CreateThread(function()
        while hall == mine do
            local me, best, gap = GetEntityCoords(cache.ped), nil, 3.2
            for car in pairs(mine.list) do
                local away = #(me - GetEntityCoords(car))
                if away < gap then best, gap = car, away end
            end
            if best ~= mine.near then
                mine.near = best
                UI('hint', best and { key = 'F', text = locale('garage.drive') } or nil)
            end
            DisableControlAction(0, 23, true) -- the cars on show cannot be entered
            DisableControlAction(0, 75, true)
            if best and not mine.busy and IsDisabledControlJustPressed(0, 23) then
                UI('hint')
                driveOut(mine.list[best])
            end
            Wait(0)
        end
        UI('hint')
    end)
    if #result.cars == 0 then Toast(locale('garage.empty')) else Toast(locale('garage.count', #result.cars), true) end
end
AddEventHandler('onResourceStop', function(resource)
    if resource ~= cache.resource or not hall then return end
    local door = hall.door
    closeHall()
    SetEntityCoordsNoOffset(cache.ped, door.x, door.y, door.z + 1.0, false, false, false)
    SetPlayerControl(cache.playerId, true, 0)
end)
