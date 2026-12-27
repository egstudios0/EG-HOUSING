-- Garages of the homes, client side. See bridge/garage_server.lua.
local kind = Bridge.garageScript

local function wait(net)
    local limit = GetGameTimer() + 5000
    while not NetworkDoesEntityExistWithNetworkId(net) and GetGameTimer() < limit do Wait(50) end
    local vehicle = NetworkDoesEntityExistWithNetworkId(net) and NetToVeh(net) or 0
    return vehicle ~= 0 and vehicle or nil
end

-- Takes a car out of the home's garage at one of its spots, with its keys
---@return number? vehicle
function Bridge.takeCar(garage, id, spot)
    if kind == 'qbx_garages' then
        if not Bridge.runs('qbx_garages') then return end
        local net = lib.callback.await('qbx_garages:server:spawnVehicle', false, id, garage, spot)
        return type(net) == 'number' and wait(net) or nil
    elseif not kind then return end
    local result = lib.callback.await('eg-housing:carOut', false, garage, id, spot) or {}
    local vehicle = result.net and wait(result.net)
    if not vehicle then return end
    local limit = GetGameTimer() + 2000
    while not NetworkHasControlOfEntity(vehicle) and GetGameTimer() < limit do NetworkRequestControlOfEntity(vehicle) Wait(20) end
    pcall(lib.setVehicleProperties, vehicle, result.props)
    Bridge.giveKeys(vehicle)
    return vehicle
end

if not kind or kind == 'qbx_garages' then return end

-- ---- Built in: the parking spots of the player's homes ----

local garages = {}
function LoadSpots()
    CreateThread(function() garages = lib.callback.await('eg-housing:spots', false) or {} end)
end
RegisterNetEvent('eg-housing:mine', function() SetTimeout(300, LoadSpots) end)
CreateThread(function() Wait(4000) LoadSpots() end)

CreateThread(function()
    local shown = false
    while true do
        local pause, near = 800, nil
        local vehicle = cache.vehicle
        if vehicle and cache.seat == -1 then
            local me = GetEntityCoords(vehicle)
            for _, garage in ipairs(garages) do
                for _, spot in ipairs(garage.spots) do
                    local away = #(me - vec3(spot.x, spot.y, spot.z))
                    if away < 25.0 then
                        pause = 0
                        DrawMarker(36, spot.x, spot.y, spot.z + 0.9, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.8, 0.8, 0.8, 255, 255, 255, 140, false, true, 2, false, nil, nil, false)
                        if away < 4.0 then near = garage end
                    end
                end
            end
        end
        if (near ~= nil) ~= shown then
            shown = near ~= nil
            UI('hint', shown and { key = 'E', text = locale('garage.park') } or nil)
        end
        if near and IsControlJustPressed(0, 38) and GetEntitySpeed(vehicle) < 3.0 then
            Call('carIn', near.name, VehToNet(vehicle), lib.getVehicleProperties(vehicle))
            Wait(500)
        end
        Wait(pause)
    end
end)
