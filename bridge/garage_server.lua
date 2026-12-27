-- Garages of the homes. With qbx_garages its own system is used, elsewhere the built-in one:
-- drive onto the parking spot and press E to put the car away, walk into the garage at the door and press F beside a car to drive it out.
-- The cars stay in the table of your framework: player_vehicles (qb) or owned_vehicles (ESX).
local kind = Bridge.garageScript

if kind == 'qbx_garages' then
    ---@param name string
    ---@param data { label: string, spots: vector4[], access: fun(source: number): boolean }
    function Bridge.garage(name, data)
        if not Bridge.runs('qbx_garages') then return end
        local points = {}
        for i, spot in ipairs(data.spots) do points[i] = { coords = spot, spawn = spot } end
        exports.qbx_garages:RegisterGarage(name, { label = data.label, vehicleType = 'car', accessPoints = points, canAccess = data.access })
    end

    -- What stands in the garage: { id, model, props }
    function Bridge.parkedList(name)
        if not Bridge.runs('qbx_vehicles') then return {} end
        local list = {}
        for _, car in ipairs(exports.qbx_vehicles:GetPlayerVehicles({ garage = name, states = 1 }) or {}) do
            list[#list + 1] = { id = car.id, model = car.modelName, props = car.props }
        end
        return list
    end

    ---@return number vehicles parked there
    function Bridge.parked(name) return #Bridge.parkedList(name) end

    -- handler returns false to refuse the car
    function Bridge.onPark(handler)
        pcall(function()
            exports.qbx_garages:registerHook('parkVehicle', function(payload) return handler(payload.garageName, payload.source) end)
        end)
    end
    return
end

if not kind then
    function Bridge.garage() end
    function Bridge.parkedList() return {} end
    function Bridge.parked() return 0 end
    function Bridge.onPark() end
    return
end

-- ---- Built in ----

local garages, refuse, busy = {}, function() end, {}
local esx = Bridge.framework == 'esx'
local TABLE, OWNER = esx and 'owned_vehicles' or 'player_vehicles', esx and 'owner' or 'citizenid'
local STATE, PLACE, PROPS = esx and 'stored' or 'state', esx and 'parking' or 'garage', esx and 'vehicle' or 'mods'
local extra = false     -- columns of jg-advancedgarages, kept up to date as well

local function has(column) return MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = ? AND column_name = ?', { TABLE, column }) > 0 end
CreateThread(function()
    if esx and not has('parking') then MySQL.query.await('ALTER TABLE owned_vehicles ADD COLUMN parking VARCHAR(60) NULL') end
    extra = has('in_garage') and has('garage_id')
end)

function Bridge.garage(name, data) garages[name] = data end
function Bridge.onPark(handler) refuse = handler end

local function rows(name)
    return MySQL.query.await(('SELECT plate, vehicle, %s AS props, %s AS owner FROM %s WHERE %s = ? AND %s = 1'):format(PROPS, OWNER, TABLE, PLACE, STATE), { name }) or {}
end
function Bridge.parkedList(name)
    local list = {}
    for i, row in ipairs(rows(name)) do
        local props = json.decode(row.props or '{}') or {}
        list[i] = { id = row.plate, model = esx and props.model or row.vehicle, props = props }
    end
    return list
end
function Bridge.parked(name) return #rows(name) end

local function near(source, spot, most) return #(GetEntityCoords(GetPlayerPed(source)) - vec3(spot.x, spot.y, spot.z)) < most end
local function trim(text) return tostring(text):match('^%s*(.-)%s*$') end

-- Parking spots a player may use
lib.callback.register('eg-housing:spots', function(source)
    local list = {}
    for name, data in pairs(garages) do
        if data.access(source) then list[#list + 1] = { name = name, label = data.label, spots = data.spots } end
    end
    return list
end)

-- What wears off while driving. The tuning is never taken from the player's game
local WORN = { 'fuelLevel', 'engineHealth', 'bodyHealth', 'tankHealth', 'dirtLevel', 'oilLevel', 'windows', 'doors', 'tyres' }

lib.callback.register('eg-housing:carIn', function(source, name, net, now)
    local data, player = garages[name], Bridge.player(source)
    local vehicle = type(net) == 'number' and NetworkGetEntityFromNetworkId(net) or 0
    if not data or not player or busy[source] or vehicle == 0 or not DoesEntityExist(vehicle) or GetEntityType(vehicle) ~= 2 or GetPedInVehicleSeat(vehicle, -1) ~= GetPlayerPed(source) or not data.access(source) then return { message = locale('error.retry') } end
    local close = false
    for _, spot in ipairs(data.spots) do close = close or near(source, spot, 7.0) end
    if not close then return { message = locale('error.far') } end
    busy[source] = true
    local plate = trim(GetVehicleNumberPlateText(vehicle))
    local row = MySQL.single.await(('SELECT plate, %s AS props FROM %s WHERE TRIM(plate) = ? AND %s = ?'):format(PROPS, TABLE, OWNER), { plate, player.id })
    if not row then busy[source] = nil return { message = locale('garage.not_yours') } end
    if refuse(name, source) == false then busy[source] = nil return {} end
    local props = json.decode(row.props or '{}') or {}
    if type(now) == 'table' then
        for _, key in ipairs(WORN) do
            local value = now[key]
            if type(value) == 'number' and value == value or type(value) == 'table' and #json.encode(value) < 400 then props[key] = value end
        end
    end
    MySQL.update.await(('UPDATE %s SET %s = 1, %s = ?, %s = ?%s WHERE plate = ?'):format(TABLE, STATE, PLACE, PROPS, extra and ', in_garage = 1, garage_id = ' .. PLACE or ''), { name, json.encode(props), row.plate })
    if DoesEntityExist(vehicle) then DeleteEntity(vehicle) end
    busy[source] = nil
    return { ok = true, message = locale('garage.parked') }
end)

lib.callback.register('eg-housing:carOut', function(source, name, plate, index)
    local data, player = garages[name], Bridge.player(source)
    local spot = data and data.spots[math.tointeger(index)]
    if not spot or not player or busy[source] or type(plate) ~= 'string' or not near(source, spot, 8.0) or not data.access(source) then return {} end
    for _, vehicle in ipairs(GetAllVehicles()) do if #(GetEntityCoords(vehicle) - vec3(spot.x, spot.y, spot.z)) < 2.5 and GetEntityRoutingBucket(vehicle) == 0 then return { full = true } end end
    busy[source] = true
    local row = MySQL.single.await(('SELECT vehicle, %s AS props FROM %s WHERE plate = ? AND %s = ? AND %s = ? AND %s = 1'):format(PROPS, TABLE, OWNER, PLACE, STATE), { plate, player.id, name })
    -- Only one of two quick tries changes the row
    if not row or MySQL.update.await(('UPDATE %s SET %s = 0%s WHERE plate = ? AND %s = 1'):format(TABLE, STATE, extra and ', in_garage = 0' or '', STATE), { plate }) == 0 then busy[source] = nil return {} end
    local props = json.decode(row.props or '{}') or {}
    local model = esx and props.model or row.vehicle
    local vehicle = CreateVehicleServerSetter(type(model) == 'number' and model or joaat(tostring(model)), 'automobile', spot.x, spot.y, spot.z + 0.3, spot.w)
    local limit = GetGameTimer() + 5000
    while not DoesEntityExist(vehicle) and GetGameTimer() < limit do Wait(50) end
    busy[source] = nil
    if not DoesEntityExist(vehicle) then
        MySQL.update.await(('UPDATE %s SET %s = 1 WHERE plate = ?'):format(TABLE, STATE), { plate })
        return {}
    end
    SetVehicleNumberPlateText(vehicle, plate)
    props.plate = plate
    return { net = NetworkGetNetworkIdFromEntity(vehicle), props = props }
end)

AddEventHandler('playerDropped', function() busy[source] = nil end)
