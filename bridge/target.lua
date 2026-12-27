-- Looking at things: ox_target, qb-target, or the key E when the server has none of them.
-- Options are written like for ox_target: { name, icon, label, distance, canInteract, onSelect }
Target = {}
local count = 0

if Bridge.target == 'ox_target' then
    function Target.zone(data) return exports.ox_target:addSphereZone(data) end
    function Target.removeZone(id) exports.ox_target:removeZone(id) end
    function Target.entity(entity, options) exports.ox_target:addLocalEntity(entity, options) end
    function Target.removeEntity(entity) exports.ox_target:removeLocalEntity(entity) end
    return
end

if Bridge.target == 'qb-target' then
    local function convert(options)
        local list, distance = {}, 2.0
        for i, option in ipairs(options) do
            list[i] = { num = i, icon = option.icon, label = option.label, canInteract = option.canInteract and function(entity) return option.canInteract(entity) end or nil, action = function(entity) option.onSelect({ entity = entity }) end }
            distance = math.max(distance, option.distance or 2.0)
        end
        return { options = list, distance = distance }
    end
    function Target.zone(data)
        count = count + 1
        local name = ('eg_housing_%d'):format(count)
        exports['qb-target']:AddCircleZone(name, data.coords, data.radius, { name = name, useZ = true, debugPoly = false }, convert(data.options))
        return name
    end
    function Target.removeZone(id) exports['qb-target']:RemoveZone(id) end
    function Target.entity(entity, options) exports['qb-target']:AddTargetEntity(entity, convert(options)) end
    function Target.removeEntity(entity) exports['qb-target']:RemoveTargetEntity(entity) end
    return
end

-- ---- No target script: the nearest thing in front of the player, key E ----

local zones, entities = {}, {}
function Target.zone(data)
    count = count + 1
    zones[count] = data
    return count
end
function Target.removeZone(id) zones[id] = nil end
function Target.entity(entity, options) entities[entity] = options end
function Target.removeEntity(entity) entities[entity] = nil end

local function open(options, entity)
    local list = {}
    for _, option in ipairs(options) do
        if not option.canInteract or option.canInteract(entity) then
            list[#list + 1] = { title = option.label, icon = option.icon, onSelect = function() option.onSelect({ entity = entity }) end }
        end
    end
    return list
end

CreateThread(function()
    local shown
    while true do
        local me, best, entity, gap = GetEntityCoords(cache.ped), nil, nil, 2.2
        local forward = GetEntityForwardVector(cache.ped)
        if not IsPauseMenuActive() and not cache.vehicle and not IsNuiFocused() then
            for _, zone in pairs(zones) do
                local away = #(me - zone.coords) - 0.4
                if away < math.max(gap, zone.radius) and away < gap then best, entity, gap = zone.options, nil, away end
            end
            for object, options in pairs(entities) do
                local at = GetEntityCoords(object)
                local flat = #(me.xy - at.xy)
                -- Things in front come before things at the side
                local ahead = flat > 0.1 and ((at.x - me.x) * forward.x + (at.y - me.y) * forward.y) / flat or 1.0
                local away = flat + (1.0 - ahead) * 0.8
                if math.abs(at.z - me.z) < 2.5 and flat < 2.2 and away < gap then best, entity, gap = options, object, away end
            end
        end
        local list = best and open(best, entity) or {}
        if #list == 0 then best = nil end
        if best ~= shown then
            shown = best
            if best then lib.showTextUI(('[E] %s'):format(#list == 1 and list[1].title or locale('bridge.use')), { position = 'right-center' }) else lib.hideTextUI() end
        end
        local till = GetGameTimer() + 250
        repeat
            if best and IsControlJustPressed(0, 38) then
                if #list == 1 then list[1].onSelect()
                else
                    lib.registerContext({ id = 'eg_housing_use', title = locale('bridge.use'), options = list })
                    lib.showContext('eg_housing_use')
                end
                break
            end
            Wait(best and 0 or 250)
        until GetGameTimer() >= till
    end
end)
