-- Furnishing: arrows move, the ring turns, the dot in the middle drags freely. Walls, tables and floors are found by themselves.
local config = require 'shared.settings'
local tool              -- the piece being placed
local REACH = 14.0

function Placing() return tool ~= nil end
local function world(x, y, z) return Space().origin + vec3(x, y, z) end

Mouse = { x = 0.5, y = 0.5, down = false, right = false, wheel = 0 }

function MouseRay()
    local rotation = GetFinalRenderedCamRot(2)
    local yaw, pitch = math.rad(rotation.z), math.rad(rotation.x)
    local forward = vec3(-math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch))
    local right = vec3(math.cos(yaw), math.sin(yaw), 0.0)
    local up = vec3(math.sin(yaw) * math.sin(pitch), -math.cos(yaw) * math.sin(pitch), math.cos(pitch))
    local reach = math.tan(math.rad(GetFinalRenderedCamFov()) / 2)
    return GetFinalRenderedCamCoord(), forward + right * ((2.0 * Mouse.x - 1.0) * reach * GetAspectRatio(false)) + up * ((1.0 - 2.0 * Mouse.y) * reach)
end

function OnScreen(point)
    local ok, x, y = GetScreenCoordFromWorldCoord(point.x, point.y, point.z)
    return ok and x or -1.0, ok and y or -1.0
end

RegisterNUICallback('mouse', function(data, cb)
    cb('ok')
    Mouse.x, Mouse.y = tonumber(data.x) or Mouse.x, tonumber(data.y) or Mouse.y
    if data.down ~= nil then Mouse.down = data.down == true end
    if data.right ~= nil then Mouse.right = data.right == true end
    if data.wheel then Mouse.wheel = data.wheel > 0 and 1 or -1 end
end)


local function probe(from, to, flags)
    local _, hit, at, normal = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, flags, cache.ped, 7))
    if hit == 1 or hit == true then return at, normal end
end

local function frame()
    local yaw = math.rad(tool.h)
    if not tool.localAxes then yaw = 0.0 end
    return vec3(math.cos(yaw), math.sin(yaw), 0.0), vec3(-math.sin(yaw), math.cos(yaw), 0.0), vec3(0.0, 0.0, 1.0)
end

local function snap(value, step) return tool.grid and math.floor(value / step + 0.5) * step or value end

local function settle(at)
    -- Looks from above, so a lamp lands on the table under it
    return probe(vec3(at.x, at.y, at.z + 1.0), vec3(at.x, at.y, at.z - 3.5), 1 + 16)
end

local function setPosition(at)
    local home = Space()
    local b, o = home.data.bounds, home.origin
    local x = math.max(o.x + b[1], math.min(o.x + b[3], at.x))
    local y = math.max(o.y + b[2], math.min(o.y + b[4], at.y))
    local z = math.max(o.z + (home.data.low or 0.0), math.min(o.z + home.data.height, at.z))
    if tool.ground and not tool.wall then
        local hit = settle(vec3(x, y, tool.at.z))
        if hit then z = hit.z - tool.low end
    end
    tool.at = vec3(x, y, z)
end

-- Lowest point of the tilted piece, so it always rests on the floor and never sinks into it
local function lowest()
    local size, base = tool.size, tool.base
    local p, r = math.rad(tool.rx), math.rad(tool.ry)
    local best = math.huge
    for _, x in ipairs({ base.x - size.x / 2, base.x + size.x / 2 }) do
        for _, y in ipairs({ base.y - size.y / 2, base.y + size.y / 2 }) do
            for _, z in ipairs({ base.z, base.z + size.z }) do
                best = math.min(best, y * math.sin(p) + (z * math.cos(r) - x * math.sin(r)) * math.cos(p))
            end
        end
    end
    return best
end

local function tilt(rx, ry)
    local function wrap(value) return (value + 540.0) % 360.0 - 180.0 end
    tool.rx, tool.ry = wrap(rx), wrap(ry)
    tool.low = lowest()
    if tool.ground then setPosition(tool.at) end
end

local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end

-- The point of an axis closest to the ray of the mouse
local function alongAxis(origin, axis)
    local from, ray = MouseRay()
    ray = ray * (1.0 / #ray)
    local gap = origin - from
    local b = dot(axis, ray)
    local base = 1.0 - b * b
    if base < 0.01 then return end
    return (b * dot(ray, gap) - dot(axis, gap)) / base
end

local function onPlane(z)
    local from, ray = MouseRay()
    if math.abs(ray.z) < 0.02 then return end
    local t = (z - from.z) / ray.z
    if t <= 0.0 or t > 60.0 then return end
    return from + ray * t
end

-- The three circles: axis of the turn, and the two directions the angle is measured between
local function circle(name)
    local h, p = math.rad(tool.h), math.rad(tool.rx)
    local side = vec3(math.cos(h), math.sin(h), 0.0)
    if name == 'tilt' then return side, vec3(-math.sin(h), math.cos(h), 0.0), vec3(0.0, 0.0, 1.0) end
    if name == 'roll' then return vec3(-math.sin(h) * math.cos(p), math.cos(h) * math.cos(p), math.sin(p)), vec3(math.sin(h) * math.sin(p), -math.cos(h) * math.sin(p), math.cos(p)), side end
    return vec3(0.0, 0.0, 1.0), vec3(1.0, 0.0, 0.0), vec3(0.0, 1.0, 0.0)
end

-- Angle of the mouse on a circle. Seen from its edge a circle cannot be hit, then the mouse just turns it sideways
local function angleOn(grip)
    local from, ray = MouseRay()
    ray = ray * (1.0 / #ray)
    local slope = dot(ray, grip.axis)
    if grip.edge == nil then grip.edge = math.abs(slope) < 0.12 end
    if grip.edge then return (Mouse.x - 0.5) * 360.0 end
    local t = dot(grip.at - from, grip.axis) / slope
    if t <= 0.0 or t > 60.0 then return end
    local way = from + ray * t - grip.at
    return math.deg(math.atan(dot(way, grip.v), dot(way, grip.u)))
end

local function segmentGap(ax, ay, bx, by)
    local aspect = GetAspectRatio(false)
    local px, py, dx, dy = (Mouse.x - ax) * aspect, Mouse.y - ay, (bx - ax) * aspect, by - ay
    local length = dx * dx + dy * dy
    local t = length > 0 and math.max(0.0, math.min(1.0, (px * dx + py * dy) / length)) or 0.0
    return math.sqrt((px - dx * t) ^ 2 + (py - dy * t) ^ 2)
end

-- Where the handles are on the screen; drawing and clicking use the same points
local function handles()
    local size = #(tool.at - GetFinalRenderedCamCoord()) * 0.17
    local x, y, z = frame()
    local ox, oy = OnScreen(tool.at)
    local shape = { origin = { ox, oy }, ring = {}, turning = tool.turning }
    for name, axis in pairs({ x = x, y = y, z = z }) do
        local sx, sy = OnScreen(tool.at + axis * size)
        shape[name] = { sx, sy }
    end
    for i = 0, 48 do
        local angle = i / 48 * 2 * math.pi
        local px, py = OnScreen(tool.at + vec3(math.cos(angle), math.sin(angle), 0.0) * (size * 1.25))
        shape.ring[#shape.ring + 1] = { px, py }
    end
    if tool.turning then
        for _, name in ipairs({ 'tilt', 'roll' }) do
            local _, u, v = circle(name)
            shape[name] = {}
            for i = 0, 48 do
                local angle = i / 48 * 2 * math.pi
                local px, py = OnScreen(tool.at + (u * math.cos(angle) + v * math.sin(angle)) * (size * (name == 'tilt' and 1.12 or 1.0)))
                shape[name][i + 1] = { px, py }
            end
        end
    end
    local yaw = math.rad(tool.h - 90.0)
    local nx, ny = OnScreen(tool.at + vec3(math.cos(yaw), math.sin(yaw), 0.0) * (size * 1.25))
    shape.front = { nx, ny }
    return shape
end

local function pick(shape)
    local best, gap = nil, 0.018
    if segmentGap(shape.origin[1], shape.origin[2], shape.origin[1], shape.origin[2]) < 0.022 then return 'free' end
    for _, name in ipairs(tool.turning and {} or { 'z', 'x', 'y' }) do
        local away = segmentGap(shape.origin[1], shape.origin[2], shape[name][1], shape[name][2])
        if away < gap then best, gap = name, away end
    end
    if best then return best end
    gap = 0.016
    for name, ring in pairs({ turn = shape.ring, tilt = shape.tilt, roll = shape.roll }) do
        for i = 1, #ring - 1 do
            local away = segmentGap(ring[i][1], ring[i][2], ring[i + 1][1], ring[i + 1][2])
            if away < gap then best, gap = name, away end
        end
    end
    return best
end

local function grab(name)
    tool.held = name
    tool.from, tool.grip = tool.at, nil
    if name == 'turn' or name == 'tilt' or name == 'roll' then
        local axis, u, v = circle(name)
        tool.axis, tool.grip = nil, { at = tool.at, axis = axis, u = u, v = v, h = tool.h, rx = tool.rx, ry = tool.ry }
        tool.grip.start = angleOn(tool.grip)
        if not tool.grip.start then tool.held = nil end
        return
    end
    local x, y, z = frame()
    tool.axis = ({ x = x, y = y, z = z })[name]
    if tool.axis then
        tool.start = alongAxis(tool.from, tool.axis)
        if name == 'z' then tool.ground = false end
    else
        tool.start = onPlane(tool.at.z)
    end
    if not tool.start then tool.held = nil end
end

-- Closes a small gap to the wall or the furniture beside it, and takes the piece out of a wall
local MAGNET = 0.14
local function magnet()
    if not tool.magnet or tool.wall then return end
    local h, size, base = math.rad(tool.h), tool.size, tool.base
    local c, s = math.cos(h), math.sin(h)
    local mid = vec3(tool.at.x + base.x * c - base.y * s, tool.at.y + base.x * s + base.y * c, tool.at.z + tool.low + math.min(0.45, size.z / 2))
    local half = { x = (math.abs(c) * size.x + math.abs(s) * size.y) / 2, y = (math.abs(s) * size.x + math.abs(c) * size.y) / 2 }
    local by = { x = 0.0, y = 0.0 }
    for axis, reach in pairs(half) do
        for _, way in ipairs({ 1.0, -1.0 }) do
            local far = (reach + MAGNET) * way
            local hit = probe(mid, mid + vec3(axis == 'x' and far or 0.0, axis == 'y' and far or 0.0, 0.0), 1 + 16)
            local gap = hit and math.abs(hit[axis] - mid[axis]) - reach
            if gap and math.abs(gap) < MAGNET and (by[axis] == 0.0 or math.abs(gap) < math.abs(by[axis])) then by[axis] = (gap - 0.005) * way end
        end
    end
    tool.at = tool.at + vec3(by.x, by.y, 0.0)
end

local function drag()
    if tool.axis then
        local now = alongAxis(tool.from, tool.axis)
        if now then
            local by = math.max(-12.0, math.min(12.0, now - tool.start))
            setPosition(tool.from + tool.axis * snap(by, 0.1))
            if tool.held ~= 'z' then magnet() end
            tool.label = ('%+.2f m'):format(snap(by, 0.1))
        end
    elseif tool.grip then
        local grip, now = tool.grip, angleOn(tool.grip)
        if now then
            local by = (now - grip.start + 540.0) % 360.0 - 180.0
            local value
            if tool.held == 'turn' then
                tool.h = snap(grip.h + by, 15.0) % 360.0
                value = tool.h
            elseif tool.held == 'tilt' then
                tilt(snap(grip.rx + by, 15.0), tool.ry)
                value = tool.rx
            else
                tilt(tool.rx, snap(grip.ry + by, 15.0))
                value = tool.ry
            end
            tool.label = ('%d°'):format(math.floor(value + 0.5))
        end
    elseif tool.wall then
        -- Pictures follow the wall under the mouse
        local from, ray = MouseRay()
        local hit, normal = probe(from, from + ray * (20.0 / #ray), 1 + 16)
        if hit and math.abs(normal.z) < 0.4 then
            tool.h = math.deg(math.atan(normal.x, -normal.y)) % 360.0
            tool.at = vec3(hit.x + normal.x * 0.004, hit.y + normal.y * 0.004, snap(hit.z, 0.05))
        end
    else
        local now = onPlane(tool.from.z)
        if now then
            local to = tool.from + (now - tool.start)
            setPosition(vec3(snap(to.x, 0.1), snap(to.y, 0.1), tool.from.z))
            magnet()
        end
    end
end


local function aimCamera(delta)
    if Mouse.right and tool.lastX then
        tool.yaw = tool.yaw - (Mouse.x - tool.lastX) * 260.0
        tool.pitch = math.max(8.0, math.min(82.0, tool.pitch + (Mouse.y - tool.lastY) * 160.0))
    end
    tool.lastX, tool.lastY = Mouse.x, Mouse.y
    if Mouse.wheel ~= 0 then
        tool.zoom = math.max(0.9, math.min(9.0, tool.zoom * (1.0 + Mouse.wheel * 0.12)))
        Mouse.wheel = 0
    end

    local ease = math.min(1.0, delta * 10.0)
    -- The camera waits while something is dragged, otherwise the piece runs away from the mouse
    if tool.walk then
        -- WASD: the camera leaves the piece and looks around the home
        local yaw = math.rad(tool.yaw)
        local x, y = tool.walk.x * delta * 3.2, tool.walk.y * delta * 3.2
        local home = Space()
        local b, o = home.data.bounds, home.origin
        local to = tool.at + tool.pan + vec3(math.cos(yaw) * x - math.sin(yaw) * y, math.sin(yaw) * x + math.cos(yaw) * y, 0.0)
        tool.pan = vec3(math.max(o.x + b[1], math.min(o.x + b[3], to.x)) - tool.at.x, math.max(o.y + b[2], math.min(o.y + b[4], to.y)) - tool.at.y, 0.0)
    end
    if not tool.held then tool.focus = tool.focus + (tool.at + tool.pan + vec3(0.0, 0.0, 0.25) - tool.focus) * ease end
    tool.far = tool.far + (tool.zoom - tool.far) * ease
    local yaw, pitch = math.rad(tool.yaw), math.rad(tool.pitch)
    local away = vec3(math.sin(yaw) * math.cos(pitch), -math.cos(yaw) * math.cos(pitch), math.sin(pitch))
    local to = tool.focus + away * tool.far
    -- The camera stays in the home
    local home = Space()
    local b, o = home.data.bounds, home.origin
    local edge = home.yard and -10.0 or 0.25
    to = vec3(math.max(o.x + b[1] + edge, math.min(o.x + b[3] - edge, to.x)), math.max(o.y + b[2] + edge, math.min(o.y + b[4] - edge, to.y)), math.max(o.z + (home.data.low or 0.2), math.min(o.z + home.data.height - 0.15, to.z)))
    SetCamCoord(tool.camera, to.x, to.y, to.z)
    PointCamAtCoord(tool.camera, tool.focus.x, tool.focus.y, tool.focus.z)
end


-- ---- One piece from start to end ----

local history = {}      -- what can be undone: { id, x, y, z, h } of moved pieces, { id } of new ones

function StopPlacing()
    if not tool then return end
    local ended = tool
    tool = nil
    Remove(ended.ghost)
    for _, piece in ipairs(ended.group or {}) do
        Remove(piece.ghost)
        if piece.item then HideItem(piece.item, false) end
    end
    if ended.group and ended.id then ForgetChosen() end
    CloseLot()
    if ended.item then HideItem(ended.item, false) end
    RenderScriptCams(false, true, 350, true, false)
    DestroyCam(ended.camera, false)
    UI('place')
    Focus(false)
    if ended.back then ended.back() end
end

local function local_(at, h, rx, ry)
    local origin = Space().origin
    return { x = at.x - origin.x, y = at.y - origin.y, z = at.z - origin.z, h = h or tool.h, rx = rx or tool.rx, ry = ry or tool.ry }
end

-- The others of a group keep their place around the piece that is held
local function around(piece)
    local yaw = math.rad(tool.h)
    return tool.at + vec3(piece.x * math.cos(yaw) - piece.y * math.sin(yaw), piece.x * math.sin(yaw) + piece.y * math.cos(yaw), piece.z), (tool.h + piece.h) % 360.0
end

local function gather(from, item)
    local group = {}
    if from.set then
        for i = 2, #from.set do
            local row = from.set[i]
            group[#group + 1] = { model = row[1], x = row[2] + 0.0, y = row[3] + 0.0, h = row[4] + 0.0, z = (row[5] or 0) + 0.0, rx = 0.0, ry = 0.0 }
        end
    elseif from.group then
        local yaw = math.rad(-item.h)
        for id, other in pairs(from.group) do
            if id ~= item.id then
                local x, y = other.x - item.x, other.y - item.y
                group[#group + 1] = { id = id, item = other, model = other.model, x = x * math.cos(yaw) - y * math.sin(yaw), y = x * math.sin(yaw) + y * math.cos(yaw), z = other.z - item.z, h = other.h - item.h, rx = other.rx or 0.0, ry = other.ry or 0.0 }
            end
        end
    end
    return #group > 0 and group or nil
end

local function inBounds(at)
    local home = Space()
    local b, o = home.data.bounds, home.origin
    return at.x >= o.x + b[1] - 0.2 and at.y >= o.y + b[2] - 0.2 and at.x <= o.x + b[3] + 0.2 and at.y <= o.y + b[4] + 0.2 and at.z <= o.z + home.data.height
end

-- from: { id, item } to move a piece that is already there, group: others that come along, set: a room set. back: called at the end
function PlaceItem(model, from, back)
    local home = Space()
    local data = Catalog.items[model]
    if tool or not home or home.visit or not data or cache.vehicle or IsEntityDead(cache.ped) then return end
    StopUsing()
    from = from or {}
    local like = from.like -- another one of a piece that is already there: beside it, turned the same way
    local size, low = SizeOf(model)
    local item = from.item
    local ahead = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 1.4 + size.y / 2, 0.0)
    local start = item and world(item.x, item.y, item.z) or vec3(ahead.x, ahead.y, (home.yard and GetEntityCoords(cache.ped).z - 0.95 or home.origin.z) + (data.wall and 1.5 or 0.02))
    if like then start = world(like.x, like.y, like.z) + vec3(math.cos(math.rad(like.h)), math.sin(math.rad(like.h)), 0.0) * (size.x + 0.05) end
    local ghost = Prop(model, start, 0.0, false)
    if not ghost then return Toast(locale('place.no_model')) end
    local group = gather(from, item)
    for _, piece in ipairs(group or {}) do
        piece.ghost = Prop(piece.model, start, 0.0, false)
        if piece.ghost then SetEntityAlpha(piece.ghost, 215, false) end
    end
    if Space() ~= home then -- left while the models were loading
        Remove(ghost)
        for _, piece in ipairs(group or {}) do Remove(piece.ghost) end
        return
    end
    for _, piece in ipairs(group or {}) do if piece.item then HideItem(piece.item, true) end end
    if item then HideItem(item, true) end
    SetEntityAlpha(ghost, 215, false)

    local zoom = math.max(1.6, math.min(home.yard and 9.0 or 6.0, #size * 1.7 + (group and 2.6 or 0.8)))
    tool = {
        group = group, set = from.set, reach = home.yard and 45.0 or REACH, model = model, id = from.id, item = item, ghost = ghost, at = start, h = (item or like) and (item or like).h or (GetEntityHeading(cache.ped) + 180.0) % 360.0, rx = (item or like) and (item or like).rx or 0.0, ry = (item or like) and (item or like).ry or 0.0, size = size, base = low, wall = data.wall, low = low.z, ground = true, grid = false, magnet = true, localAxes = true, pan = vec3(0.0, 0.0, 0.0),
        yaw = GetEntityHeading(cache.ped), pitch = 34.0, zoom = zoom, far = zoom, focus = start, alive = GetGameTimer(), camera = CreateCam('DEFAULT_SCRIPTED_CAMERA', true), back = back,
    }
    tool.low = lowest()
    if (item or like) and not data.wall and not home.yard then tool.ground = math.abs((item or like).z + lowest()) < 0.05 end
    local mine = tool
    if data.wall and not item then tool.ground = false end
    tool.low = lowest()
    if not item then setPosition(start) end
    Mouse.down, Mouse.right, Mouse.wheel = false, false, 0
    aimCamera(1.0)
    SetCamFov(tool.camera, 55.0)
    SetCamNearClip(tool.camera, 0.05)
    RenderScriptCams(true, true, 400, true, false)
    Focus(true)
    UI('place', from.set and { title = locale('set.' .. from.set.name), price = from.price, image = data.image, moving = false, single = true } or { title = group and locale('place.group', #group + 1) or Label(data), group = group ~= nil, price = not from.id and data.price + math.min(config.delivery.most, math.floor(data.price * config.delivery.part + 0.5)) or nil, image = data.image, moving = from.id ~= nil, color = data.color })

    CreateThread(function()
        local wasDown, before = false, GetGameTimer()
        local reach = GetEntityCoords(cache.ped)
        while tool == mine do
            local now = GetGameTimer()
            aimCamera((now - before) / 1000)
            before = now
            local shape = handles()
            if Mouse.down and not wasDown and not Mouse.right then
                local name = pick(shape)
                if name then grab(name) end
            elseif not Mouse.down then
                tool.held, tool.label = nil, nil
            end
            wasDown = Mouse.down
            if tool.held then drag() end
            SetEntityCoordsNoOffset(ghost, tool.at.x, tool.at.y, tool.at.z, false, false, false)
            SetEntityRotation(ghost, tool.rx, tool.ry, tool.h, 2, true)
            tool.reason = #(tool.at - reach) > tool.reach and locale('place.far') or home.yard and not OnLot(tool.at.x, tool.at.y) and locale('yard.outside') or nil
            for _, piece in ipairs(tool.group or {}) do
                local at, h = around(piece)
                if piece.ghost then
                    SetEntityCoordsNoOffset(piece.ghost, at.x, at.y, at.z, false, false, false)
                    SetEntityRotation(piece.ghost, piece.rx, piece.ry, h, 2, true)
                    SetEntityDrawOutline(piece.ghost, true)
                end
                if not inBounds(at) then tool.reason = locale('place.outside') end
            end
            SetEntityDrawOutline(ghost, true)
            if tool.reason then SetEntityDrawOutlineColor(255, 107, 102, 255) else SetEntityDrawOutlineColor(53, 196, 141, 255) end
            shape = handles()
            shape.hover = tool.held or pick(shape)
            shape.held, shape.label, shape.reason, shape.ground, shape.grid, shape.axes, shape.magnet = tool.held, tool.label, tool.reason, tool.ground, tool.grid, tool.localAxes, tool.magnet
            UI('gizmo', shape)
            if IsEntityDead(cache.ped) or now - tool.alive > 6000 or Space() ~= home then StopPlacing() end
            Wait(0)
        end
    end)
    return true
end

local function remember(step)
    -- The garden and the rooms are undone apart
    if #history > 0 and history[#history].yard ~= step.yard then history = {} end
    history[#history + 1] = step
end

-- again: puts another one of the same piece
local function confirm(again)
    if not tool or tool.sending then return end
    if tool.reason then return Toast(tool.reason) end
    tool.sending = true
    local mine, spot = tool, local_(tool.at)
    local result
    local yard = Space().yard and Space().id or nil
    if mine.set then
        local places = { spot }
        for _, piece in ipairs(mine.group) do
            local at, h = around(piece)
            places[#places + 1] = local_(at, h, 0.0, 0.0)
        end
        result = Call('setBuy', mine.set.name, places)
        if result.ok then remember({ sell = result.ids }) end
    elseif mine.group then
        local to, old = { spot }, { mine.item }
        spot.id = mine.id
        for i, piece in ipairs(mine.group) do
            local at, h = around(piece)
            to[i + 1] = local_(at, h, piece.rx, piece.ry)
            to[i + 1].id, old[i + 1] = piece.id, piece.item
        end
        result = Call('itemsMove', to)
        if result.ok then
            local many = {}
            for i, item in ipairs(old) do many[i] = { id = item.id, x = item.x, y = item.y, z = item.z, h = item.h, rx = item.rx, ry = item.ry } end
            remember({ many = many })
        end
    elseif mine.id then
        local old = mine.item
        if yard then result = Call('yardPut', yard, nil, mine.id, spot) else result = Call('itemMove', mine.id, spot) end
        if result.ok and old then remember({ yard = yard, id = mine.id, x = old.x, y = old.y, z = old.z, h = old.h, rx = old.rx, ry = old.ry }) end
    else
        if yard then result = Call('yardPut', yard, mine.model, nil, spot) else result = Call('itemBuy', mine.model, spot) end
        if result.ok then remember({ yard = yard, sell = { result.id } }) end
    end
    if tool ~= mine then return end
    mine.sending = false
    if not result.ok then return end
    if again and not mine.id and not mine.set then
        -- The next one starts beside the last
        local size, yaw = SizeOf(mine.model), math.rad(mine.h)
        setPosition(mine.at + vec3(math.cos(yaw), math.sin(yaw), 0.0) * (size.x + 0.05))
    else
        StopPlacing()
    end
end

function UndoItem()
    local step = table.remove(history)
    if not step then return Toast(locale('place.no_undo')) end
    if step.sell then
        for _, id in ipairs(step.sell) do Call('itemSell', id) end
    elseif step.many then Call('itemsMove', step.many)
    elseif step.yard then Call('yardPut', step.yard, nil, step.id, step)
    else Call('itemMove', step.id, step) end
end
function ForgetItems() history = {} end

RegisterNUICallback('place', function(data, cb)
    cb('ok')
    if not tool then return end
    local action = data.action
    if action == 'alive' then tool.alive = GetGameTimer()
    elseif action == 'cancel' then StopPlacing()
    elseif action == 'confirm' then confirm(false)
    elseif action == 'again' then confirm(true)
    elseif action == 'grid' then tool.grid = not tool.grid
    elseif action == 'magnet' then tool.magnet = not tool.magnet
    elseif action == 'walk' then
        local x, y = tonumber(data.x) or 0, tonumber(data.y) or 0
        tool.walk = (x ~= 0 or y ~= 0) and { x = x, y = y } or nil
    elseif action == 'look' then tool.pan = vec3(0.0, 0.0, 0.0)
    elseif action == 'axes' then tool.localAxes = not tool.localAxes
    elseif action == 'turning' then tool.turning = not tool.group and not tool.turning
    elseif action == 'straight' then tilt(0.0, 0.0)
    elseif action == 'ground' then
        tool.ground = not tool.ground
        if tool.ground then setPosition(tool.at) end
    elseif action == 'left' or action == 'right' then
        if not tool.wall then tool.h = (tool.h + (action == 'left' and 15.0 or -15.0)) % 360.0 end
    end
end)
