-- Homes in memory, who may do what, and what every player sees.
local config = require 'shared.settings'
local interiors = require 'data.homes'
local testing = GetConvar('eg_test', GetConvar('la_test', 'false')) == 'true'

Estate = {
    homes = {},             -- [id] = row of the database, JSON decoded, with keys, lease and items
    inside = {},            -- [source] = { id, visit, warrant }
    interiors = interiors,
    testing = testing,
    ready = false,
}
local homes, inside = Estate.homes, Estate.inside

function Estate.log(id, who, action, amount, detail)
    MySQL.insert('INSERT INTO eg_housing_log (home, citizenid, action, amount, detail) VALUES (?, ?, ?, ?, ?)', { id, who or '', action, amount or 0, detail and tostring(detail):sub(1, 250) or '' })
end

function Estate.toast(source, text, good) if source then TriggerClientEvent('eg-housing:toast', source, text, good or false) end end
function Estate.tell(citizenid, text, good) Estate.toast(citizenid and Bridge.source(citizenid), text, good) end

function Estate.money(value)
    local text = tostring(math.floor(value + 0.5)):reverse():gsub('(%d%d%d)', '%1' .. locale('number.separator')):reverse()
    return '$' .. (text:gsub('^%' .. locale('number.separator'), ''))
end

function Estate.number(value) return type(value) == 'number' and value == value and value > -20000.0 and value < 20000.0 end

-- One action at a time for every home and every person, so nothing is sold or paid twice
local busy = {}
function Estate.lock(keys, action)
    for _, key in ipairs(keys) do if busy[key] then return { message = locale('error.busy') } end end
    for _, key in ipairs(keys) do busy[key] = true end
    local ok, result = pcall(action)
    for _, key in ipairs(keys) do busy[key] = nil end
    if not ok then
        lib.print.error(result)
        return { message = locale('error.retry') }
    end
    return result
end

local last = {}
function Estate.fast(source, name, gap)
    local now, mine = GetGameTimer(), last[source] or {}
    last[source] = mine
    if mine[name] and now - mine[name] < (gap or 400) then return true end
    mine[name] = now
end

-- ---- Rights ----

-- The person who lives there: the tenant of a rented home, otherwise the owner
function Estate.resident(home) return home.lease and home.lease.tenant or home.owner end

---@return 'owner' | 'tenant' | 'key' | nil role, table? key
function Estate.role(home, citizenid)
    if not citizenid then return end
    if home.lease then
        if home.lease.tenant == citizenid then return 'tenant' end
    elseif home.owner == citizenid then
        return 'owner'
    end
    local key = home.keys[citizenid]
    if key then return 'key', key end
end

---@param right 'storage' | 'furnish' | 'garage'
function Estate.can(home, citizenid, right)
    local role, key = Estate.role(home, citizenid)
    return role == 'owner' or role == 'tenant' or role == 'key' and key[right] == true
end

-- Weeks of unpaid bills of the person who lives there
function Estate.missed(home) return home.lease and home.lease.missed or home.missed end
function Estate.sealed(home) return home.missed >= config.unpaid.seal end
function Estate.powered(home) return Estate.missed(home) < config.unpaid.power and home.missed < config.unpaid.power end
-- A home with the extra storage has half as much room again
function Estate.class(home)
    local class = config.class[interiors[home.interior].class]
    if not (home.live and home.live.guard.store) then return class end
    return { items = class.items, slots = math.floor(class.slots * 1.5), weight = math.floor(class.weight * 1.5) }
end

-- Where the inside of a home is. The game's own apartments never move
function Estate.spotOf(interior, spot)
    local data = interiors[interior]
    if not data.fixed then return spot end
    return { x = data.fixed[1] + data.bounds[3] / 2, y = data.fixed[2] + data.bounds[4] / 2, z = data.fixed[3] }
end

function Estate.agent(source, level)
    local player = Bridge.player(source)
    return player and player.job == config.job.name and player.grade >= level and player or nil
end

function Estate.near(source, at, range)
    local ped = GetPlayerPed(source)
    return ped ~= 0 and #(GetEntityCoords(ped) - vec3(at.x, at.y, at.z)) <= range
end

function Estate.atDoor(source, home, range)
    return GetPlayerRoutingBucket(source) == 0 and Estate.near(source, home.door, range or 4.0)
end

-- ---- What players see ----

-- Visitors can look around empty homes, never where someone lives
function Estate.visitable(home) return not home.lease and (home.for_rent or (home.for_sale or home.auction ~= nil) and not home.owner) end

local function open(home) return { id = home.id, label = home.label, zone = home.zone, interior = home.interior, door = home.door, price = home.price, rent = home.rent, sale = home.for_sale, lease = home.for_rent, taken = Estate.resident(home) ~= nil, visit = Estate.visitable(home), garages = #home.garages, sealed = Estate.sealed(home), broken = home.broken, starter = home.starter, locked = home.locked, city = home.owner == nil and home.lease == nil, party = home.party ~= nil, pried = Estate.pried(home), photo = home.photo, auction = home.auction and { ends = home.auction.ends, bid = home.auction.bid, any = home.auction.by ~= nil } } end

local function mine(home, citizenid)
    local role, key = Estate.role(home, citizenid)
    if not role and home.owner == citizenid then role = 'landlord' end
    if not role then return end
    return { role = role, storage = Estate.can(home, citizenid, 'storage'), furnish = Estate.can(home, citizenid, 'furnish'), garage = Estate.can(home, citizenid, 'garage'), hide = home.live ~= nil and home.live.guard.hide == true and Estate.can(home, citizenid, 'storage'), parcels = Estate.can(home, citizenid, 'furnish') and Estate.parcels(home) or 0 }
end

local function private(source)
    local player = Bridge.player(source)
    local list = {}
    if player then
        for id, home in pairs(homes) do
            if home.status == 'live' then list[tostring(id)] = mine(home, player.id) end
        end
    end
    return list
end

function Estate.refresh(source) TriggerClientEvent('eg-housing:mine', source, private(source)) end

-- After every change of a home. everyone: its public part changed too
function Estate.changed(home, everyone)
    if home.status == 'live' and everyone ~= false then
        -- Rooms of the starter building are only sent to the people who can use them
        TriggerClientEvent('eg-housing:home', -1, home.id, open(home))
    end
    for source in pairs(Bridge.players()) do Estate.refresh(source) end
end

function Estate.removed(id) TriggerClientEvent('eg-housing:home', -1, id, nil) end

lib.callback.register('eg-housing:sync', function(source)
    while not Estate.ready do Wait(100) end
    local list = {}
    for _, home in pairs(homes) do if home.status == 'live' then list[#list + 1] = open(home) end end
    return { homes = list, mine = private(source), testing = testing }
end)

-- ---- Loading ----

local function decode(text) return type(text) == 'string' and json.decode(text) or nil end
local function flag(value) return value == true or value == 1 end

function Estate.add(row)
    local home = {
        id = row.id, label = row.label, zone = row.zone, interior = row.interior, status = row.status,
        area = decode(row.area) or {}, door = decode(row.door), spot = decode(row.spot), garages = decode(row.garages) or {},
        price = row.price, rent = row.rent, for_sale = flag(row.for_sale), for_rent = flag(row.for_rent),
        owner = row.owner, owned_at = row.owned_at, agent = row.agent, locked = flag(row.locked), broken = flag(row.broken),
        internet = flag(row.internet), missed = row.missed, starter = flag(row.starter),
        loan = row.loan or 0, loan_week = row.loan_week or 0, auction = decode(row.auction),
        keys = {}, items = {}, orders = {},
    }
    if not interiors[home.interior] or not home.door or not home.spot then return lib.print.warn(('home %s is broken and was not loaded'):format(row.id)) end
    -- Homes of older versions stood higher, where the map can reach
    home.spot = Estate.spotOf(home.interior, home.spot)
    if not interiors[home.interior].fixed and home.spot.z > home.door.z - config.depth + 1.0 then home.spot.z = home.door.z - config.depth end
    homes[home.id] = home
    return home
end

-- Rows of deleted characters. qb and ESX tell nobody about them, so they are looked for at every start
local function sweep()
    if not Bridge.people then return end
    local gone = ('NOT EXISTS (SELECT 1 FROM %s p WHERE CONVERT(p.%s USING utf8mb4) COLLATE utf8mb4_unicode_ci = CONVERT(t.%%s USING utf8mb4) COLLATE utf8mb4_unicode_ci)'):format(Bridge.people[1], Bridge.people[2])
    if (tonumber(MySQL.scalar.await(('SELECT COUNT(*) FROM %s'):format(Bridge.people[1]))) or 0) == 0 then return end
    for _, row in ipairs({ { 'eg_housing_leases', 'tenant' }, { 'eg_housing_keys', 'citizenid' }, { 'eg_housing_items', 'owner' }, { 'eg_housing_orders', 'owner' }, { 'eg_housing_bills', 'citizenid' } }) do
        MySQL.query.await(('DELETE t FROM %s t WHERE %s'):format(row[1], gone:format(row[2])))
    end
    MySQL.query.await(('UPDATE eg_housing_homes t SET t.owner = NULL WHERE t.owner IS NOT NULL AND %s'):format(gone:format('owner')))
end

-- The script had another name before. Its tables and the cars in its garages move over once
local function rename()
    local function has(name) return MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = ?', { name }) > 0 end
    if not has('la_estate_homes') or has('eg_housing_homes') then return end
    for _, name in ipairs({ 'homes', 'leases', 'keys', 'items', 'photos', 'state', 'orders', 'bills', 'log' }) do
        if has('la_estate_' .. name) then MySQL.query.await(('RENAME TABLE la_estate_%s TO eg_housing_%s'):format(name, name)) end
    end
    if has('player_vehicles') then MySQL.query.await("UPDATE player_vehicles SET garage = CONCAT('eg_housing_', SUBSTRING(garage, 11)) WHERE garage LIKE 'la\\_estate\\_%'") end
    lib.print.info('the data of the old name was moved over')
end

local function load()
    rename()
    for statement in LoadResourceFile(cache.resource, 'install/install.sql'):gsub('%-%-[^\n]*', ''):gmatch('[^;]+') do
        if statement:find('%S') then MySQL.query.await(statement) end
    end
    -- Columns that came with later versions: table, first new column, what is added
    for _, row in ipairs({
        { 'eg_housing_items', 'rx', 'ADD COLUMN rx FLOAT NOT NULL DEFAULT 0 AFTER h, ADD COLUMN ry FLOAT NOT NULL DEFAULT 0 AFTER rx' },
        { 'eg_housing_items', 'yard', 'ADD COLUMN yard TINYINT(1) NOT NULL DEFAULT 0 AFTER placed' },
        { 'eg_housing_keys', 'share', 'ADD COLUMN share TINYINT UNSIGNED NOT NULL DEFAULT 0 AFTER garage' },
        { 'eg_housing_homes', 'loan', 'ADD COLUMN loan INT NOT NULL DEFAULT 0 AFTER starter, ADD COLUMN loan_week INT NOT NULL DEFAULT 0 AFTER loan, ADD COLUMN auction TEXT NULL AFTER loan_week' },
    }) do
        if MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = ? AND column_name = ?', { row[1], row[2] }) == 0 then MySQL.query.await(('ALTER TABLE %s %s'):format(row[1], row[3])) end
    end
    MySQL.query.await('ALTER TABLE eg_housing_state MODIFY data MEDIUMTEXT NOT NULL')
    local ok, problem = pcall(sweep)
    if not ok then lib.print.warn(("deleted characters were not cleaned up: %s"):format(problem)) end
    -- An owner who deleted the character leaves the home to the city
    MySQL.query.await('UPDATE eg_housing_homes SET for_sale = 1, missed = 0, owned_at = 0 WHERE status = ? AND owner IS NULL AND starter = 0 AND auction IS NULL AND for_sale = 0 AND for_rent = 0 AND id NOT IN (SELECT home FROM eg_housing_leases)', { 'live' })
    MySQL.query.await('DELETE FROM eg_housing_homes WHERE starter = 1 AND id NOT IN (SELECT home FROM eg_housing_leases)')
    for _, row in ipairs(MySQL.query.await('SELECT * FROM eg_housing_homes')) do Estate.add(row) end
    for _, row in ipairs(MySQL.query.await('SELECT * FROM eg_housing_leases')) do
        if homes[row.home] then homes[row.home].lease = { tenant = row.tenant, weekly = row.weekly, deposit = row.deposit, missed = row.missed, since = row.since, free_until = row.free_until, ends_at = row.ends_at } end
    end
    for _, row in ipairs(MySQL.query.await('SELECT * FROM eg_housing_keys')) do
        if homes[row.home] then homes[row.home].keys[row.citizenid] = { name = row.name, storage = flag(row.storage), furnish = flag(row.furnish), garage = flag(row.garage), share = row.share or 0 } end
    end
    for _, row in ipairs(MySQL.query.await('SELECT * FROM eg_housing_items WHERE home IS NOT NULL')) do
        if homes[row.home] then homes[row.home].items[row.id] = Estate.item(row) end
    end
    for _, row in ipairs(MySQL.query.await('SELECT * FROM eg_housing_state')) do
        if homes[row.home] then Estate.loadLiving(homes[row.home], row.data) end
    end
    for _, row in ipairs(MySQL.query.await('SELECT * FROM eg_housing_orders')) do
        if homes[row.home] then homes[row.home].orders[row.id] = { model = row.model, paid = row.paid, due = row.due, owner = row.owner } end
    end
    for _, row in ipairs(MySQL.query.await('SELECT home FROM eg_housing_photos')) do if homes[row.home] then homes[row.home].photo = true end end
    for _, home in pairs(homes) do Estate.garage(home) end
    Estate.ready = true
end

function Estate.item(row)
    return { id = row.id, owner = row.owner, model = row.model, x = row.x, y = row.y, z = row.z, h = row.h, rx = row.rx, ry = row.ry, placed = flag(row.placed), yard = flag(row.yard) or nil, power = flag(row.power), code = row.code, paid = row.paid, bought_at = row.bought_at }
end

---@return number seconds
function Estate.now() return os.time() end

CreateThread(function()
    Bridge.addJob(config.job.name, { label = config.job.label, defaultDuty = true, offDutyPay = false, grades = config.job.grades })
    -- The script was restarted while people were in a home: their game put them on the street, the server follows
    for source in pairs(Bridge.players()) do
        if GetPlayerRoutingBucket(source) >= config.bucket then
            Bridge.setBucket(source, 0)
            Player(source).state:set('inProperty', false, true)
            Player(source).state:set('laHome', nil, true)
            Bridge.setMeta(source, 'currentPropertyId', nil)
        end
    end
    load()
end)

-- ---- People come and go ----

Bridge.onLoad(function(source) Estate.refresh(source) end)
AddEventHandler('playerDropped', function() last[source] = nil end)

-- The character is gone: what the script keeps in memory has to follow. The rows are cleaned up by sweep() at the next start
Bridge.onDelete(function(citizenid)
    for id, home in pairs(homes) do
        local changed = home.keys[citizenid] ~= nil
        home.keys[citizenid] = nil
        if home.lease and home.lease.tenant == citizenid then
            home.lease, changed = nil, true
            if home.starter then
                MySQL.query('DELETE FROM eg_housing_homes WHERE id = ?', { id })
                homes[id] = nil
                Estate.removed(id)
                goto next
            end
        end
        for item, data in pairs(home.items) do if data.owner == citizenid then home.items[item] = nil end end
        if home.owner == citizenid then
            home.owner, home.owned_at, home.missed, home.for_sale, home.keys, changed = nil, 0, 0, true, {}, true
            MySQL.update('UPDATE eg_housing_homes SET owner = NULL, owned_at = 0, missed = 0, for_sale = 1 WHERE id = ?', { id })
            MySQL.query('DELETE FROM eg_housing_keys WHERE home = ?', { id })
        end
        Estate.yardSend(home)
        if changed then Estate.changed(home) end
        ::next::
    end
end)
