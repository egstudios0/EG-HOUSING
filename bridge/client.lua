-- Small things from other scripts, client side: keys, clothes, weather. Every one is optional.
local config = require 'shared.settings'

-- ---- Vehicle keys ----

function Bridge.hasKeys(vehicle)
    if Bridge.runs('qbx_vehiclekeys') then return exports.qbx_vehiclekeys:GetIsVehicleAccessible(vehicle) == true end
    if Bridge.runs('qb-vehiclekeys') then return exports['qb-vehiclekeys']:HasKeys(GetVehicleNumberPlateText(vehicle)) == true end
    return true
end

-- Called when a car leaves the built-in garage. Add your own key script here
function Bridge.giveKeys(vehicle)
    local plate = GetVehicleNumberPlateText(vehicle)
    if Bridge.runs('qbx_vehiclekeys') or Bridge.runs('qb-vehiclekeys') then TriggerEvent('vehiclekeys:client:SetOwner', plate)
    elseif Bridge.runs('qs-vehiclekeys') then exports['qs-vehiclekeys']:GiveKeys(plate, GetDisplayNameFromVehicleModel(GetEntityModel(vehicle)), true)
    elseif Bridge.runs('wasabi_carlock') then exports.wasabi_carlock:GiveKey(plate)
    elseif Bridge.runs('cd_garage') then TriggerEvent('cd_garage:AddKeys', plate)
    elseif Bridge.runs('vehicles_keys') then TriggerServerEvent('vehicles_keys:selfGiveVehicleKeys', plate) end
end

-- ---- Clothes and saved outfits ----

function Bridge.wardrobe()
    if Bridge.runs('illenium-appearance') then TriggerEvent('illenium-appearance:client:openOutfitMenu')
    elseif Bridge.runs('qb-clothing') then TriggerEvent('qb-clothing:client:openOutfitMenu')
    elseif Bridge.runs('esx_skin') then TriggerEvent('esx_skin:openSaveableMenu')
    else Toast(locale('bridge.no_clothes')) end
end

function Bridge.firstClothes() if Bridge.framework ~= 'esx' then TriggerEvent('qb-clothes:client:CreateFirstCharacter') end end

-- ---- Weather: the weather script stops changing the sky while someone is inside ----

function Bridge.weather(inside)
    if Bridge.runs('Renewed-Weathersync') then LocalPlayer.state:set('syncWeather', not inside, false)
    elseif Bridge.runs('qb-weathersync') then TriggerEvent(inside and 'qb-weathersync:client:DisableSync' or 'qb-weathersync:client:EnableSync')
    elseif Bridge.runs('cd_easytime') then TriggerEvent('cd_easytime:PauseSync', inside)
    elseif Bridge.runs('vSync') then TriggerEvent('vSync:toggle', not inside) end
end

-- ---- Police call without a dispatch script: a message and a mark on the map for two minutes ----

RegisterNetEvent('eg-housing:police', function(text, at)
    Toast(text)
    PlaySoundFrontend(-1, 'Lose_1st', 'GTAO_FM_Events_Soundset', true)
    local blip = AddBlipForCoord(at.x, at.y, at.z)
    SetBlipSprite(blip, 161)
    SetBlipColour(blip, 1)
    SetBlipScale(blip, 1.0)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandSetBlipName(blip)
    SetTimeout(120000, function() RemoveBlip(blip) end)
end)

-- Hour of the street. Inside a home the clock of the game stands still, so it is counted on from the moment the player went in
local street, since = 12 * 60, 0
CreateThread(function()
    while true do
        if not InHome or not InHome() then street, since = GetClockHours() * 60 + GetClockMinutes(), GetGameTimer() end
        Wait(2000)
    end
end)
function Bridge.hour()
    local time = GlobalState.currentTime
    if type(time) == 'table' and time.hour then return time.hour end
    return math.floor((street + (GetGameTimer() - since) / 2000) / 60) % 24
end
lib.callback.register('eg-housing:hour', function() return Bridge.hour() end)

-- The page asks for its texts here
RegisterNUICallback('locale', function(_, cb) cb(lib.getLocales()) end)
