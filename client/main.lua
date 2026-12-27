-- The street side: homes on the map, doors, signs, blips and talking to the page.
local config = require 'shared.settings'
Catalog = require 'data.catalog'
Interiors = require 'data.homes'
Homes = {}              -- [id] = what the server tells about a home
Mine = {}               -- [id as text] = { role, storage, furnish, garage }
local zones, blips, signs = {}, {}, {}
local pageReady = false
local testing = false

if config.props then Catalog.join(require 'data.props') end

function Label(item)
    local text = item.label
    if text:sub(1, 1) == '@' then text = locale(text:sub(2)) end
    if item.look then return ('%s, %s'):format(text, locale(item.look:sub(2))) end
    return item.number and ('%s %d'):format(text, item.number) or text
end

-- ---- Page ----

function UI(action, data) if pageReady then SendNUIMessage({ action = action, data = data }) end end
function Toast(text, good) if text and text ~= '' then UI('toast', { text = text, good = good or false }) end end
RegisterNetEvent('eg-housing:toast', Toast)

local pageOpen = false
function Focus(on, keep)
    pageOpen = on
    SetNuiFocus(on, on)
    SetNuiFocusKeepInput(on and keep == true)
    LocalPlayer.state:set('laMenu', on or nil, false)
end
function PageOpen() return pageOpen end

function Call(name, ...)
    local result = lib.callback.await('eg-housing:' .. name, false, ...)
    if type(result) == 'table' and result.message then Toast(result.message, result.ok) end
    return result or {}
end

-- ---- Small helpers ----

-- Pictures go to the server slowly and one after the other: too much at once and the game loses its connection
local SPEED = 48 * 1024     -- bytes a second
function SendPicture(name, ...)
    local args = { ... }
    TriggerLatentServerEvent(name, SPEED, ...)
    Wait(math.ceil(#args[#args] / SPEED * 1000) + 250)
end

function LoadModel(name)
    local hash = type(name) == 'number' and name or joaat(name)
    if not IsModelInCdimage(hash) then return end
    RequestModel(hash)
    local limit = GetGameTimer() + 10000
    while not HasModelLoaded(hash) and GetGameTimer() < limit do Wait(0) end
    return HasModelLoaded(hash) and hash or nil
end

local made = {}
function Prop(name, at, heading, solid, rx, ry)
    local hash = LoadModel(name)
    if not hash then return end
    local object = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityRotation(object, rx or 0.0, ry or 0.0, heading or 0.0, 2, true)
    FreezeEntityPosition(object, true)
    if solid == false then SetEntityCollision(object, false, false) end
    made[object] = true
    return object
end
function Remove(object)
    if not object then return end
    made[object] = nil
    if DoesEntityExist(object) then DeleteEntity(object) end
end

function Fade(out, time)
    time = time or 350
    if out then DoScreenFadeOut(time) else DoScreenFadeIn(time) end
    local limit = GetGameTimer() + time + 200
    while GetGameTimer() < limit and not (out and IsScreenFadedOut() or not out and IsScreenFadedIn()) do Wait(0) end
end

function Teleport(at, heading)
    local ped = cache.ped
    RequestCollisionAtCoord(at.x, at.y, at.z)
    SetEntityCoordsNoOffset(ped, at.x, at.y, at.z, false, false, false)
    if heading then
        SetEntityHeading(ped, heading)
        SetGameplayCamRelativeHeading(0.0)
        SetGameplayCamRelativePitch(-8.0, 1.0)
    end
end

function Ground(at)
    local found, z = GetGroundZFor_3dCoord(at.x, at.y, at.z + 1.0, false)
    return found and vec3(at.x, at.y, z) or vec3(at.x, at.y, at.z)
end

function MyHome(id) return Mine[tostring(id)] end

-- ---- Doors ----

local function status(home)
    if home.sealed then return 'sealed' end
    if home.auction then return 'auction' end
    return home.sale and home.lease and 'both' or home.sale and 'sale' or home.lease and 'lease' or home.taken and 'taken' or 'closed'
end

function Listing(home)
    local interior = Interiors[home.interior]
    return {
        id = home.id, label = home.label, interior = home.interior, name = interior.name, area = interior.area, layout = interior.layout, class = interior.class, status = status(home),
        price = home.price, rent = home.rent, tax = math.floor(home.price * config.bills.tax + 0.5), garages = home.garages, sale = home.sale, lease = home.lease, visit = home.visit, auction = home.auction, photo = home.photo, loan = config.loan and home.city and home.sale and { now = math.ceil(home.price * config.loan.down), week = math.ceil(math.floor(home.price * (1 - config.loan.down) * (1 + config.loan.fee) + 0.5) / config.loan.weeks), weeks = config.loan.weeks } or nil,
        zone = GetLabelText(home.zone) ~= 'NULL' and GetLabelText(home.zone) or home.zone,
    }
end

local function customer(id, kind)
    local target = NearestPlayer(4.0)
    if not target then return Toast(locale('deal.no_customer')) end
    Call('offer', id, GetPlayerServerId(target), kind)
end

function NearestPlayer(range)
    local me, best, gap = GetEntityCoords(cache.ped), nil, range
    for _, player in ipairs(GetActivePlayers()) do
        if player ~= cache.playerId then
            local away = #(GetEntityCoords(GetPlayerPed(player)) - me)
            if away < gap then best, gap = player, away end
        end
    end
    return best
end

local function agentAllowed(level)
    local name, grade = Bridge.job()
    return name == config.job.name and grade >= level
end
AgentAllowed = agentAllowed

local function police()
    local _, _, kind = Bridge.job()
    return kind == 'leo'
end

local function breakDoor(id)
    local start = Call('breakStart', id)
    if not start.ok then return end
    local home = Homes[id]
    local done = lib.progressCircle({
        duration = start.time, label = locale('police.breaking'), position = 'bottom', canCancel = true, disable = { move = true, car = true, combat = true },
        anim = { dict = 'missheistfbi3b_ig7', clip = 'lift_fibagent_loop', flag = 1 },
    })
    if done and home then Call('breakDone') end
end

local function options(id)
    local function has(check) return function() local home = Homes[id] return home ~= nil and check(home, MyHome(id)) end end
    local function lives(mine) return mine ~= nil and mine.role ~= 'landlord' end
    return {
        { name = 'enter', icon = 'fa-solid fa-door-open', label = locale('door.enter'), canInteract = has(function(home, mine) return not home.sealed and (lives(mine) or home.taken and (not home.locked or home.broken or home.party or home.pried) or Invited == id) end), onSelect = function() EnterHome(id) end },
        { name = 'look', icon = 'fa-solid fa-sign-hanging', label = locale('door.look'), canInteract = has(function(home, mine) return not home.sealed and (home.sale or home.lease or home.auction) and not (mine and mine.role ~= 'key') end), onSelect = function() OpenListing(id) end },
        { name = 'ring', icon = 'fa-solid fa-bell', label = locale('door.ring'), canInteract = has(function(home, mine) return home.taken and not lives(mine) and not home.sealed end), onSelect = function() Call('ring', id) PlaySoundFrontend(-1, 'DOOR_BUZZ', 'MP_PLAYER_APARTMENT', true) end },
        { name = 'lock', icon = 'fa-solid fa-key', label = locale('door.lock'), canInteract = has(function(home, mine) return lives(mine) and not home.broken and not home.sealed end), onSelect = function() Call('lock', id) end },
        { name = 'parcel', icon = 'fa-solid fa-box', label = locale('delivery.take'), canInteract = has(function(_, mine) return mine ~= nil and (mine.parcels or 0) > 0 end), onSelect = function()
            if lib.progressCircle({ duration = 3000, label = locale('delivery.carrying'), position = 'bottom', canCancel = true, disable = { move = true, combat = true }, anim = { dict = 'anim@heists@box_carry@', clip = 'idle', flag = 49 } }) then Call('parcel', id) end
        end },
        { name = 'menu', icon = 'fa-solid fa-house-user', label = locale('door.menu'), canInteract = has(function(_, mine) return mine ~= nil end), onSelect = function() OpenHome(id) end },
        { name = 'repair', icon = 'fa-solid fa-hammer', label = locale('door.repair', config.police.repair), canInteract = has(function(home, mine) return home.broken and mine ~= nil and (mine.role == 'owner' or mine.role == 'tenant') end), onSelect = function() Call('repair', id) end },
        { name = 'sell', icon = 'fa-solid fa-file-signature', label = locale('door.offer_sale'), canInteract = has(function(home) return home.sale and not home.sealed and agentAllowed(config.grade.sell) end), onSelect = function() customer(id, 'buy') end },
        { name = 'let', icon = 'fa-solid fa-file-contract', label = locale('door.offer_lease'), canInteract = has(function(home) return home.lease and not home.sealed and agentAllowed(config.grade.sell) end), onSelect = function() customer(id, 'rent') end },
        { name = 'warrant', icon = 'fa-solid fa-scale-balanced', label = locale('police.warrant'), canInteract = has(function(home) return home.taken and police() end), onSelect = function() Call('warrant', id) end },
        { name = 'break', icon = 'fa-solid fa-hammer', label = locale('police.break'), canInteract = has(function(home) return home.taken and not home.broken and police() end), onSelect = function() breakDoor(id) end },
        { name = 'pick', icon = 'fa-solid fa-unlock', label = locale('rob.pick'), canInteract = has(function(home, mine) return home.taken and home.locked and not home.broken and not home.sealed and not home.starter and mine == nil and not police() and CanPick() end), onSelect = function() PickLock(id) end },
        { name = 'letter', icon = 'fa-solid fa-envelope', label = locale('life.letter'), canInteract = has(function(home, mine) return home.taken and not lives(mine) end), onSelect = function() WriteLetter(id) end },
        { name = 'garage', icon = 'fa-solid fa-warehouse', label = locale('garage.enter'), canInteract = has(function(home, mine) return home.garages > 0 and mine ~= nil and mine.garage == true end), onSelect = function() WalkIntoGarage(id) end },
        { name = 'snap', icon = 'fa-solid fa-camera', label = locale('photo.listing'), canInteract = has(function(home) return not home.taken and not home.starter and agentAllowed(config.grade.sell) end), onSelect = function() TakeListingPhoto(id) end },
        { name = 'raid', icon = 'fa-solid fa-person-through-window', label = locale('police.go_in'), canInteract = has(function(home, mine) return home.taken and home.broken and police() and not lives(mine) end), onSelect = function() EnterHome(id) end },
    }
end

local function unzone(id)
    if zones[id] then Target.removeZone(zones[id]) zones[id] = nil end
    if blips[id] then RemoveBlip(blips[id]) blips[id] = nil end
end

local function blip(home)
    if blips[home.id] then RemoveBlip(blips[home.id]) blips[home.id] = nil end
    local mine = MyHome(home.id)
    local sprite, color, name
    if mine and mine.role ~= 'landlord' and config.blips.own then
        sprite, color, name = 40, mine.role == 'key' and 3 or 2, home.label
    elseif not home.sealed and not mine and (home.sale or home.lease or home.auction) and config.blips.market then
        sprite, color, name = (home.sale or home.auction) and 374 or 375, home.auction and 5 or 0, home.auction and locale('auction.title') or home.sale and locale('blip.sale') or locale('blip.lease')
    end
    if not sprite then return end
    local made_ = AddBlipForCoord(home.door.x, home.door.y, home.door.z)
    SetBlipSprite(made_, sprite)
    SetBlipColour(made_, color)
    SetBlipScale(made_, mine and 0.75 or 0.55)
    SetBlipAsShortRange(made_, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(name)
    EndTextCommandSetBlipName(made_)
    blips[home.id] = made_
end

local function dropSign(id) if signs[id] then Remove(signs[id]) signs[id] = nil end end

-- Rooms of the starter building share one door: only the own room is shown there
local function zone(home)
    unzone(home.id)
    if home.starter and not MyHome(home.id) and not police() and Invited ~= home.id then return end
    zones[home.id] = Target.zone({
        coords = vec3(home.door.x, home.door.y, home.door.z + 1.0), radius = home.starter and 1.0 or 1.2, drawSprite = true, options = (function()
            local list = options(home.id)
            for _, option in ipairs(list) do option.name, option.distance = 'eg-housing:' .. option.name .. home.id, 2.2 end
            return list
        end)(),
    })
    blip(home)
end

RegisterNetEvent('eg-housing:home', function(id, home)
    Homes[id] = home
    dropSign(id)
    if home then zone(home) else unzone(id) end
    UI('changed', { id = id })
end)

RegisterNetEvent('eg-housing:mine', function(list)
    local before = Mine
    Mine = list or {}
    for id, home in pairs(Homes) do
        local a, b = before[tostring(id)], Mine[tostring(id)]
        if (a and a.role) ~= (b and b.role) then zone(home) end
    end
    UI('changed', {})
end)

RegisterNetEvent('eg-housing:invited', function(id)
    Invited = id
    if Homes[id] then zone(Homes[id]) end
    Toast(locale('door.come_in'), true)
    SetTimeout(60000, function() if Invited == id then Invited = nil if Homes[id] then zone(Homes[id]) end end end)
end)

local function sync()
    CreateThread(LoadYards)
    local data = lib.callback.await('eg-housing:sync', false)
    if not data then return end
    testing, Mine = data.testing, data.mine
    for id in pairs(Homes) do unzone(id) end
    Homes = {}
    for _, home in ipairs(data.homes) do Homes[home.id] = home zone(home) end
end

RegisterNUICallback('ready', function(_, cb) pageReady = true cb({ testing = testing }) end)

-- ---- Signs in front of homes on the market ----

local SIGNS = { 'prop_forsale_dyn_01', 'prop_forsale_tri_01', 'prop_forsale_sign_01' }
CreateThread(function()
    while true do
        Wait(1200)
        local me = GetEntityCoords(cache.ped)
        for id, home in pairs(Homes) do
            local near = not home.sealed and (home.sale or home.lease) and not InHome() and #(me - vec3(home.door.x, home.door.y, home.door.z)) < 45.0
            if near and not signs[id] then
                local yaw = math.rad(home.door.h)
                local at = Ground(vec3(home.door.x - math.sin(yaw) * 2.2 + math.cos(yaw) * 1.9, home.door.y + math.cos(yaw) * 2.2 + math.sin(yaw) * 1.9, home.door.z + 1.0))
                for _, name in ipairs(SIGNS) do
                    if IsModelInCdimage(joaat(name)) then signs[id] = Prop(name, at, home.door.h + 180.0, false) break end
                end
                signs[id] = signs[id] or 0
            elseif not near and signs[id] then
                dropSign(id)
            end
        end
    end
end)

-- ---- City storage ----

CreateThread(function()
    local at = config.escrow.at
    Target.zone({
        coords = vec3(at.x, at.y, at.z), radius = 1.4, drawSprite = true,
        options = { { name = 'eg-housing:escrow', icon = 'fa-solid fa-boxes-stacked', label = locale('escrow.open'), distance = 2.5, onSelect = function()
            local result = Call('escrow')
            if result.ok then Inventory.open(result.stash) end
        end } },
    })
    local spot = AddBlipForCoord(at.x, at.y, at.z)
    SetBlipSprite(spot, 473)
    SetBlipColour(spot, 0)
    SetBlipScale(spot, 0.55)
    SetBlipAsShortRange(spot, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(locale('escrow.label'))
    EndTextCommandSetBlipName(spot)
    sync()
end)

Bridge.onReady(function() SetTimeout(1500, sync) end)

-- Shots start the timer that keeps people out of homes
CreateThread(function()
    local sent = 0
    while true do
        if IsPedArmed(cache.ped, 4) then
            if IsPedShooting(cache.ped) and GetGameTimer() - sent > 5000 then
                sent = GetGameTimer()
                TriggerServerEvent('eg-housing:fight')
            end
            Wait(0)
        else
            Wait(800)
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= cache.resource then return end
    for object in pairs(made) do if DoesEntityExist(object) then DeleteEntity(object) end end
    for id in pairs(Homes) do unzone(id) end
    if pageOpen then Focus(false) end
end)
