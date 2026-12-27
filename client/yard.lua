-- Gardens: shows the furniture of the lots around the player, and opens the lot for furnishing.
local config = require 'shared.settings'
local yards = {}        -- [id] = { items = { [id] = item }, near }
local lot               -- the lot that is furnished right now

function StartFlame(item, height, size)
    if not item.power then return end
    local object = item.object
    lib.requestNamedPtfxAsset('core')
    if item.object ~= object or not DoesEntityExist(object) then return end
    -- The fire of a fireplace is wide and low. When the game does not know it the campfire takes its place
    for _, name in ipairs(item.yard and { 'ent_amb_beach_campfire' } or { 'ent_ray_heli_aprtmnt_l_fire', 'ent_amb_beach_campfire' }) do
        UseParticleFxAsset('core')
        item.flame = StartParticleFxLoopedOnEntity(name, object, 0.0, -0.02, height, 0.0, 0.0, 0.0, size, false, false, false)
        if item.flame and item.flame ~= 0 and DoesParticleFxLoopedExist(item.flame) then return end
    end
end
function StopFlame(item)
    if item.flame then StopParticleFxLooped(item.flame, false) end
    item.flame = nil
end

local function hide(item)
    StopFlame(item)
    if item.object then Target.removeEntity(item.object) end
    Remove(item.object)
    item.object = nil
end

local function show(id, item)
    local home, data = Homes[id], Catalog.items[item.model]
    if not home or not data or item.object or not IsModelInCdimage(joaat(item.model)) then return end
    item.origin, item.yard = vec3(home.door.x, home.door.y, home.door.z), id
    local object = Prop(item.model, item.origin + vec3(item.x, item.y, item.z), item.h, not data.flat, item.rx, item.ry)
    local yard = yards[id]
    if not object then return end
    if not yard or not yard.near or yard.items[item.id] ~= item or item.object then return Remove(object) end
    item.object = object
    SetEntityLodDist(object, 150)
    Target.entity(object, ItemOptions(item, data))
    if data.use == 'fire' then StartFlame(item, 0.15, 0.8) end
end

local function drop(id)
    local yard = yards[id]
    if not yard then return end
    yard.near = false
    for _, item in pairs(yard.items) do hide(item) end
end

local function fill(id, items)
    drop(id)
    yards[id] = nil
    if #items == 0 then return end
    local yard = { items = {}, near = false }
    for _, item in ipairs(items) do yard.items[item.id] = item end
    yards[id] = yard
end

RegisterNetEvent('eg-housing:yard', fill)
RegisterNetEvent('eg-housing:yardItem', function(id, key, data)
    local yard = yards[id] or { items = {}, near = false }
    yards[id] = yard
    if yard.items[key] then hide(yard.items[key]) end
    yard.items[key] = data
    if data and yard.near then show(id, data) end
end)
RegisterNetEvent('eg-housing:home', function(id, home) if not home then fill(id, {}) end end)

function LoadYards()
    for id in pairs(yards) do fill(id, {}) end
    for _, yard in ipairs(lib.callback.await('eg-housing:yards', false) or {}) do fill(yard.id, yard.items) end
end

CreateThread(function()
    while true do
        Wait(1500)
        local me, inside = GetEntityCoords(cache.ped), InHome() ~= nil
        for id, yard in pairs(yards) do
            local home = Homes[id]
            local away = home and not inside and #(me - vec3(home.door.x, home.door.y, home.door.z)) or math.huge
            if not yard.near and away < config.yard.show then
                yard.near = true
                for _, item in pairs(yard.items) do
                    if yard.near then show(id, item) end
                end
            elseif yard.near and away > config.yard.show + 15.0 then
                drop(id)
            end
        end
    end
end)

-- ---- Furnishing the lot ----

---@return table? the home around the player, or the lot that is open
function Space() return InHome() or lot end
function CloseLot() lot = nil end

function OnLot(x, y)
    if not lot or not lot.area then return true end
    local within, j = false, #lot.area
    for i = 1, #lot.area do
        local a, b = lot.area[i], lot.area[j]
        if (a.y > y) ~= (b.y > y) and x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x then within = not within end
        j = i
    end
    return within
end

function PlaceInYard(id, model, from, back)
    if InHome() or lot then return end
    local result = Call('yardOpen', id)
    if not result.ok then return end
    local door, b = result.door, { math.huge, math.huge, -math.huge, -math.huge }
    for _, corner in ipairs(result.area) do
        b[1], b[2], b[3], b[4] = math.min(b[1], corner.x - door.x), math.min(b[2], corner.y - door.y), math.max(b[3], corner.x - door.x), math.max(b[4], corner.y - door.y)
    end
    lot = { id = id, yard = true, area = result.area, origin = vec3(door.x, door.y, door.z), data = { bounds = b, height = 12.0, low = -10.0 }, items = yards[id] and yards[id].items or {} }
    if not PlaceItem(model, from, back) then lot = nil end
end

-- The border of the lot while it is furnished
CreateThread(function()
    while true do
        if lot and Placing() then
            local z = lot.origin.z + 0.4
            for i = 1, #lot.area do
                local a, b = lot.area[i], lot.area[i % #lot.area + 1]
                DrawLine(a.x, a.y, z, b.x, b.y, z, 53, 196, 141, 220)
            end
            Wait(0)
        else
            Wait(400)
        end
    end
end)
