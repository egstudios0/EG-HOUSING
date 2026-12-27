-- Once a week: tax, power, water, internet and rent. Debts, and what happens to those who do not pay.
local config = require 'shared.settings'
local catalog = require 'data.catalog'
local homes = Estate.homes

local WEEK = 604800

-- ---- What a home uses ----

local function drugLamps()
    local list = {}
    local ok, rows = pcall(MySQL.query.await, 'SELECT bucket, COUNT(*) AS amount FROM la_drug_stations WHERE kind = ? AND bucket >= ? GROUP BY bucket', { 'lamp', config.bucket })
    for _, row in ipairs(ok and rows or {}) do list[row.bucket - config.bucket] = row.amount end
    return list
end

---@return table use { power, water, internet, rows }
function Estate.usage(home, lamps)
    local fixed = config.bills
    local use = { power = fixed.power + (Estate.living(home).climate and config.climate or 0), water = fixed.water, internet = home.internet and fixed.internet or 0, rows = {} }
    local counts = {}
    for _, item in pairs(home.items) do
        local data = item.placed and catalog.items[item.model]
        if data and data.watt then
            counts[data.label] = counts[data.label] or { label = data.label, count = 0, amount = 0 }
            counts[data.label].count, counts[data.label].amount = counts[data.label].count + 1, counts[data.label].amount + data.watt
            use.power = use.power + data.watt
        end
        if data and data.water then use.water = use.water + fixed.washer end
    end
    for _, row in pairs(counts) do use.rows[#use.rows + 1] = row end
    if lamps and lamps > 0 then
        use.power = use.power + lamps * fixed.drugLamp
        use.rows[#use.rows + 1] = { label = '@bill.grow_lamp', count = lamps, amount = lamps * fixed.drugLamp }
    end
    table.sort(use.rows, function(a, b) return a.amount > b.amount end)
    return use
end

-- ---- Debts ----

-- Pays the unpaid bills of one person for one home from an amount in hand
---@return number used
function Estate.settle(home, citizenid, amount)
    local used = 0
    for _, bill in ipairs(MySQL.query.await('SELECT id, amount FROM eg_housing_bills WHERE home = ? AND citizenid = ? AND paid = 0 ORDER BY id', { home.id, citizenid })) do
        local part = math.min(bill.amount, amount - used)
        used = used + part
        -- What the money does not cover is written off, the home is gone anyway
        MySQL.update.await('UPDATE eg_housing_bills SET paid = 1 WHERE id = ?', { bill.id })
    end
    return used
end

local function setMissed(home, citizenid, weeks)
    if home.lease and home.lease.tenant == citizenid then
        home.lease.missed = weeks
        MySQL.update.await('UPDATE eg_housing_leases SET missed = ? WHERE home = ?', { weeks, home.id })
    elseif home.owner == citizenid then
        home.missed = weeks
        MySQL.update.await('UPDATE eg_housing_homes SET missed = ? WHERE id = ?', { weeks, home.id })
    end
end

local names = { tax = 'bank.tax', rent = 'bank.rent', power = 'bank.power', water = 'bank.water', internet = 'bank.internet', insurance = 'guard.insurance', loan = 'loan.title' }

-- One bill. Unpaid ones wait as a debt, the bank never goes below zero
---@return boolean paid
local function charge(home, citizenid, kind, amount, detail)
    if amount <= 0 then return true end
    local paid = Bridge.charge(citizenid, amount, 'estate-' .. kind)
    MySQL.insert.await('INSERT INTO eg_housing_bills (home, citizenid, kind, amount, paid, detail) VALUES (?, ?, ?, ?, ?, ?)', { home.id, citizenid, kind, amount, paid and 1 or 0, detail and json.encode(detail) or nil })
    if paid then Bridge.statement(citizenid, locale(names[kind]), amount, home.label, 'withdraw') end
    return paid
end

-- ---- The week ----

-- The city owns the home again and offers it as new
function Estate.toCity(home)
    home.price = Estate.price(home.interior, home.zone, #home.garages)
    home.rent = math.floor(home.price * config.rent.rate + 0.5)
    home.owner, home.owned_at, home.missed, home.keys, home.locked, home.for_sale, home.for_rent, home.loan, home.loan_week = nil, 0, 0, {}, true, true, true, 0, 0
    MySQL.query.await('DELETE FROM eg_housing_keys WHERE home = ?', { home.id })
    MySQL.update.await('UPDATE eg_housing_homes SET owner = NULL, owned_at = 0, missed = 0, loan = 0, loan_week = 0, locked = 1, for_sale = 1, for_rent = 1, price = ?, rent = ? WHERE id = ?', { home.price, home.rent, home.id })
end

local function sellByCity(home)
    local owner = home.owner
    Estate.empty(home.id, locale('door.sealed'))
    local worth = math.floor(Estate.price(home.interior, home.zone, #home.garages) * config.recover)
    local rest = math.max(0, worth - Estate.settle(home, owner, worth) - (home.loan or 0))
    Estate.keep(home, owner)
    Bridge.credit(owner, rest, 'estate-recover')
    Bridge.statement(owner, locale('bank.city_sale'), rest, home.label, 'deposit')
    Estate.tell(owner, locale('bill.city_sold', home.label, Estate.money(rest)))
    Estate.log(home.id, owner, 'citysale', rest)
    Estate.toCity(home)
    Estate.auction(home)
end

local function weekOf(home, lamps, now)
    local person = Estate.resident(home)
    if home.owner and (not home.lease and now - home.owned_at < config.grace * 86400) then return end
    local use = Estate.usage(home, lamps)
    -- Roommates pay their part first. What they cannot pay stays with the resident
    for citizenid, key in pairs(home.keys) do
        if (key.share or 0) > 0 then
            for _, kind in ipairs({ 'power', 'water', 'internet' }) do
                local part = math.floor(use[kind] * key.share / 100)
                if part > 0 and part <= use[kind] and Bridge.charge(citizenid, part, 'estate-' .. kind) then
                    use[kind] = use[kind] - part
                    Bridge.statement(citizenid, locale(names[kind]), part, home.label, 'withdraw')
                end
            end
        end
    end
    if Estate.living(home).insured and not Bridge.charge(person, config.insurance.week, 'estate-insurance') then
        home.live.insured = false
        Estate.touch(home)
        Estate.tell(person, locale('guard.insurance_ended', home.label))
    end

    if home.owner then
        local paid = charge(home, home.owner, 'tax', math.floor(Estate.price(home.interior, home.zone, #home.garages) * config.bills.tax + 0.5))
        if (home.loan or 0) > 0 then
            local part = math.min(home.loan, home.loan_week)
            home.loan = home.loan - part
            MySQL.update.await('UPDATE eg_housing_homes SET loan = ? WHERE id = ?', { home.loan, home.id })
            paid = charge(home, home.owner, 'loan', part) and paid
            if home.loan == 0 then Estate.tell(home.owner, locale('loan.done', home.label), true) end
        end
        if home.lease then
            setMissed(home, home.owner, paid and home.missed or home.missed + 1)
        else
            paid = charge(home, person, 'power', use.power, use.rows) and paid
            paid = charge(home, person, 'water', use.water) and paid
            paid = charge(home, person, 'internet', use.internet) and paid
            setMissed(home, person, paid and home.missed or home.missed + 1)
        end
        if not paid then Estate.tell(home.owner, locale(home.missed >= config.unpaid.seal and 'bill.sealed' or home.missed >= config.unpaid.power and 'bill.no_power' or 'bill.unpaid', home.label)) end
    end

    local lease = home.lease
    if lease and now >= lease.free_until and now - lease.since >= config.grace * 86400 then
        local paid = charge(home, lease.tenant, 'rent', lease.weekly)
        if paid and home.owner then
            local income = lease.weekly - math.floor(lease.weekly * config.rent.tax + 0.5)
            Bridge.credit(home.owner, income, 'estate-rent')
            Bridge.statement(home.owner, locale('bank.rent_income'), income, home.label, 'deposit')
        end
        paid = charge(home, lease.tenant, 'power', use.power, use.rows) and paid
        paid = charge(home, lease.tenant, 'water', use.water) and paid
        paid = charge(home, lease.tenant, 'internet', use.internet) and paid
        setMissed(home, lease.tenant, paid and lease.missed or lease.missed + 1)
        if not paid then Estate.tell(lease.tenant, locale('bill.unpaid', home.label)) end
    end

    if config.suspicious and use.power >= config.suspicious then
        Estate.log(home.id, person, 'power', use.power)
        Bridge.tellPolice(function(source) Estate.toast(source, locale('police.power', home.label, Estate.money(use.power))) end)
    end

    if home.lease and home.lease.missed >= config.unpaid.rent then
        Estate.endLease(home, true)
    elseif home.owner and home.missed >= config.unpaid.sale then
        if home.lease then Estate.endLease(home) end
        sellByCity(home)
    end
    if homes[home.id] then
        Estate.changed(home)
        TriggerClientEvent('eg-housing:power', -1, home.id, Estate.powered(home))
        if Estate.sealed(home) then Estate.empty(home.id, locale('door.sealed')) end
    end
end

function Estate.week()
    local lamps, now, list = drugLamps(), os.time(), {}
    for _, home in pairs(homes) do if home.status == 'live' and (home.owner or home.lease) then list[#list + 1] = home end end
    for _, home in ipairs(list) do
        -- Someone may be buying it this very second: wait instead of skipping its bills
        local tries, done = 0, nil
        repeat
            done = Estate.lock({ 'home' .. home.id }, function() weekOf(home, lamps[home.id], now) return { ok = true } end).ok
            tries = tries + 1
            if not done then Wait(250) end
        until done or tries > 20
        Wait(20)
    end
    MySQL.query('DELETE FROM eg_housing_bills WHERE paid = 1 AND created_at < NOW() - INTERVAL 60 DAY')
    MySQL.query('DELETE FROM eg_housing_items WHERE home IS NULL AND expires IS NOT NULL AND expires < ?', { now })
    lib.print.info(('weekly bills: %d homes'):format(#list))
end

-- Number of the current bill week. It grows at the chosen day and hour
local function current()
    local now = os.time()
    local date = os.date('*t', now)
    local back = (date.wday - config.week.day) % 7
    local start = os.time({ year = date.year, month = date.month, day = date.day - back, hour = config.week.hour, min = 0, sec = 0 })
    if start > now then start = start - WEEK end
    return math.floor((start + WEEK / 2) / WEEK)
end

CreateThread(function()
    while not Estate.ready do Wait(500) end
    local stored = GetResourceKvpInt('week')
    if stored == 0 then SetResourceKvpInt('week', current()) end
    while true do
        Wait(30000)
        Estate.leases()
        if current() > GetResourceKvpInt('week') then
            SetResourceKvpInt('week', current()) -- written first: a crash may skip a week, but never charges it twice
            Estate.week()
        end
    end
end)

lib.addCommand(config.commands.week, { help = locale('command.week'), restricted = config.admin }, function(source)
    if not Estate.testing then return Estate.toast(source, locale('error.testing')) end
    -- The first days do not count in a test
    for _, home in pairs(homes) do
        home.owned_at = math.max(0, home.owned_at - 4 * 86400)
        if home.lease then home.lease.since, home.lease.free_until = home.lease.since - 4 * 86400, 0 end
    end
    Estate.week()
    Estate.toast(source, locale('bill.week_done'), true)
end)

-- ---- Paying ----

lib.callback.register('eg-housing:pay', function(source, id)
    local player = Bridge.player(source)
    id = math.tointeger(tonumber(id))
    if not player or not id then return { message = locale('error.retry') } end
    return Estate.lock({ 'home' .. id, 'person' .. player.id }, function()
        local sum = MySQL.scalar.await('SELECT COALESCE(SUM(amount), 0) FROM eg_housing_bills WHERE home = ? AND citizenid = ? AND paid = 0', { id, player.id })
        sum = math.floor(tonumber(sum) or 0)
        if sum <= 0 then return { message = locale('bill.nothing') } end
        if not Bridge.pay(source, 'bank', sum, 'estate-debt') then return { message = locale('error.money') } end
        -- Late rent still belongs to the landlord
        local home = homes[id]
        if home and home.owner and home.lease and home.lease.tenant == player.id then
            local late = math.floor(tonumber(MySQL.scalar.await('SELECT COALESCE(SUM(amount), 0) FROM eg_housing_bills WHERE home = ? AND citizenid = ? AND paid = 0 AND kind = ?', { id, player.id, 'rent' })) or 0)
            Bridge.credit(home.owner, late - math.floor(late * config.rent.tax + 0.5), 'estate-rent')
        end
        MySQL.update.await('UPDATE eg_housing_bills SET paid = 1 WHERE home = ? AND citizenid = ? AND paid = 0', { id, player.id })
        Bridge.statement(player.id, locale('bank.debt'), sum, home and home.label or '', 'withdraw')
        if home then
            setMissed(home, player.id, 0)
            Estate.changed(home)
            TriggerClientEvent('eg-housing:power', -1, id, Estate.powered(home))
        end
        return { ok = true, message = locale('bill.all_paid') }
    end)
end)

lib.callback.register('eg-housing:internet', function(source, id, on)
    local home = Estate.byResident(source, id)
    if not home then return { message = locale('error.not_yours') } end
    home.internet = on == true
    MySQL.update('UPDATE eg_housing_homes SET internet = ? WHERE id = ?', { home.internet and 1 or 0, id })
    return { ok = true }
end)

-- Everything the home menu shows
lib.callback.register('eg-housing:home', function(source, id)
    local home, player = homes[math.tointeger(tonumber(id))], Bridge.player(source)
    if not home or not player then return end
    local role = Estate.role(home, player.id) or home.owner == player.id and 'landlord'
    if not role then return end
    local lamps = (role == 'owner' or role == 'tenant') and drugLamps()[home.id] or nil
    local key = home.keys[player.id]
    local use, keys, items, counted = Estate.usage(home, lamps), {}, {}, 0
    for citizenid, key in pairs(home.keys) do keys[#keys + 1] = { id = citizenid, name = key.name, storage = key.storage, furnish = key.furnish, garage = key.garage, share = key.share } end
    table.sort(keys, function(a, b) return a.name < b.name end)
    for item, data in pairs(home.items) do
        counted = counted + 1
        items[#items + 1] = { id = item, model = data.model, placed = data.placed, yard = data.yard, fresh = os.time() - data.bought_at < config.refund.minutes * 60, paid = data.paid }
    end
    table.sort(items, function(a, b) return a.id > b.id end)
    local tax = math.floor(Estate.price(home.interior, home.zone, #home.garages) * config.bills.tax + 0.5)
    local bills = MySQL.query.await('SELECT id, kind, amount, paid, UNIX_TIMESTAMP(created_at) AS at FROM eg_housing_bills WHERE home = ? AND citizenid = ? ORDER BY paid, id DESC LIMIT 24', { home.id, player.id })
    for _, bill in ipairs(bills) do bill.paid = bill.paid == true or bill.paid == 1 end
    local lease, live = home.lease, Estate.living(home)
    local there, waiting, nextAt = Estate.parcels(home)
    local names, guests = {}, 0
    local layouts = {}
    for i, layout in ipairs(live.layouts) do layouts[i] = { name = layout.name, count = #layout.at } end
    for _, target in ipairs(Estate.people(home.id)) do
        local who = Bridge.player(target)
        if who and Estate.role(home, who.id) then names[#names + 1] = ('%s %s'):format(who.first or '', who.last or '') else guests = guests + 1 end
    end
    return {
        live = { lights = live.lights, evening = live.evening, leave = live.leave, clean = math.floor(live.clean + 0.5), trash = math.floor(live.trash + 0.5), bag = live.trash >= config.dirt.bag, finish = live.finish, guard = live.guard, armed = live.armed, insured = live.insured, climate = live.climate, blinds = live.blinds, chime = live.chime or 1, events = live.events, letters = live.letters, scores = live.scores, songs = live.songs }, music = Estate.music(home), links = config.music.links and Bridge.musicSites() or nil, party = Estate.party(home) and home.party or nil, loan = home.owner == player.id and home.loan or 0, loanWeek = home.loan_week, share = key and key.share or 0, layouts = layouts, people = names, guests = guests, rang = home.rang,
        parcels = { there = there, waiting = waiting, next = nextAt },
        id = home.id, label = home.label, role = role, interior = home.interior, price = home.price, rent = home.rent, sale = home.for_sale, lease = home.for_rent, garages = #home.garages, locked = home.locked, broken = home.broken,
        internet = home.internet, missed = role == 'landlord' and home.missed or Estate.missed(home), sealed = Estate.sealed(home), keys = role ~= 'key' and keys or {}, me = player.id,
        items = items, count = counted, limit = Estate.class(home).items, use = use, tax = home.owner == player.id and tax or 0, starter = home.starter,
        weekly = lease and lease.weekly, ends = lease and lease.ends_at, tenant = lease ~= nil, bills = bills, worth = Estate.price(home.interior, home.zone, #home.garages),
        furnish = Estate.can(home, player.id, 'furnish'), yard = Estate.yardOpen(source, home), inside = Estate.inside[source] ~= nil and Estate.inside[source].id == home.id,
    }
end)
