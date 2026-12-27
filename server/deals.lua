-- Buying, renting, selling and moving out.
local config = require 'shared.settings'
local homes = Estate.homes
local offers = {}       -- [customer] = { home, kind, agent, till }

local function count(citizenid)
    local owned, rented = 0, 0
    for _, home in pairs(homes) do
        if home.owner == citizenid then owned = owned + 1 end
        if home.lease and home.lease.tenant == citizenid and not home.starter then rented = rented + 1 end
    end
    return owned, rented
end

-- A room in the starter building ends when its tenant moves to a home of their own
local function leaveStarter(citizenid)
    for id, home in pairs(homes) do
        if home.starter and home.lease and home.lease.tenant == citizenid then
            Estate.empty(id)
            Estate.keep(home, citizenid)
            homes[id] = nil
            MySQL.query.await('DELETE FROM eg_housing_homes WHERE id = ?', { id })
            Estate.removed(id)
            Estate.tell(citizenid, locale('deal.starter_over'))
        end
    end
end

-- Furniture and stored things of someone who no longer lives there wait at the city storage
function Estate.keep(home, citizenid)
    local expires, moved = os.time() + config.escrow.days * 86400, 0
    for id in pairs(home.items) do
        home.items[id] = nil
        moved = moved + 1
    end
    if moved > 0 then MySQL.update.await('UPDATE eg_housing_items SET home = NULL, owner = ?, placed = 0, yard = 0, expires = ? WHERE home = ?', { citizenid, expires, home.id }) end
    Estate.yardSend(home)
    Estate.keepOrders(home)
    -- The next resident finds the home clean, with the lights as new
    -- Floors and walls are part of the home and stay, lights and layouts start again
    local old = Estate.living(home)
    home.live, home.party, home.music, home.pried = nil, nil, nil, nil
    local live = Estate.living(home)
    live.finish, live.chime, live.blinds = old.finish, old.chime, old.blinds
    for _, key in ipairs({ 'alarm', 'sensor', 'steel', 'camera', 'hide', 'store' }) do live.guard[key] = old.guard[key] end
    Estate.touch(home)
    Estate.keepStash(home, citizenid)
    if moved > 0 then Estate.tell(citizenid, locale('escrow.moved', config.escrow.days)) end
end

local function clearKeys(home)
    home.keys = {}
    MySQL.query('DELETE FROM eg_housing_keys WHERE home = ?', { home.id })
end

function Estate.owned(citizenid) return (count(citizenid)) end

-- Makes someone the owner, without money
function Estate.handOver(home, citizenid)
    home.owner, home.owned_at, home.for_sale, home.for_rent, home.missed, home.locked, home.loan, home.loan_week = citizenid, os.time(), false, false, 0, true, 0, 0
    clearKeys(home)
    MySQL.update.await('UPDATE eg_housing_homes SET owner = ?, owned_at = ?, for_sale = 0, for_rent = 0, missed = 0, locked = 1, loan = 0, loan_week = 0 WHERE id = ?', { citizenid, home.owned_at, home.id })
    leaveStarter(citizenid)
end

-- ---- Buying ----

local function buy(source, home, agent, loan)
    local player = Bridge.player(source)
    if not player or not home or home.status ~= 'live' then return { message = locale('error.retry') } end
    return Estate.lock({ 'home' .. home.id, 'person' .. player.id }, function()
        if not home.for_sale or home.lease then return { message = locale('deal.not_for_sale') } end
        local seller = home.owner
        if seller == player.id then return { message = locale('deal.own') } end
        if count(player.id) >= config.limit then return { message = locale('deal.limit', config.limit) } end
        local price = home.price
        if loan and (seller or not config.loan) then return { message = locale('loan.city_only') } end
        local now = loan and math.ceil(price * config.loan.down) or price
        if not Bridge.pay(source, 'bank', now, 'estate-buy') then return { message = locale('error.money') } end

        -- The old owner's debt is settled from the price
        local rest, debt = price, 0
        if seller then
            Estate.empty(home.id, locale('door.sold'))
            debt = Estate.settle(home, seller, price)
            rest = price - debt - math.floor(price * config.dues + 0.5) - (home.loan or 0)
        end
        local share = agent and agent ~= player.id and agent ~= seller and math.floor(price * config.commission + 0.5) or 0
        if seller then
            rest = math.max(0, rest - share)
            Estate.keep(home, seller)
            Bridge.credit(seller, rest, 'estate-sold')
            Bridge.statement(seller, locale('bank.sold'), rest, home.label, 'deposit')
            Estate.tell(seller, locale('deal.sold', home.label, Estate.money(rest)), true)
        else
            Estate.empty(home.id)
        end
        if share > 0 then
            Bridge.credit(agent, share, 'estate-commission')
            Bridge.statement(agent, locale('bank.commission'), share, home.label, 'deposit')
            local who = Bridge.source(agent) and Bridge.player(Bridge.source(agent))
            Estate.log(home.id, agent, 'commission', share, who and ('%s %s'):format(who.first or '', who.last or '') or '')
            Estate.tell(agent, locale('deal.commission', Estate.money(share)), true)
        end

        home.owner, home.owned_at, home.for_sale, home.for_rent, home.missed, home.locked = player.id, os.time(), false, false, 0, true
        home.loan = loan and math.floor((price - now) * (1 + config.loan.fee) + 0.5) or 0
        home.loan_week = loan and math.ceil(home.loan / config.loan.weeks) or 0
        clearKeys(home)
        MySQL.update.await('UPDATE eg_housing_homes SET owner = ?, owned_at = ?, for_sale = 0, for_rent = 0, missed = 0, locked = 1, loan = ?, loan_week = ? WHERE id = ?', { player.id, home.owned_at, home.loan, home.loan_week, home.id })
        Bridge.statement(player.id, locale('bank.bought'), now, home.label, 'withdraw')
        Estate.log(home.id, player.id, 'buy', price, seller or 'city')
        leaveStarter(player.id)
        Estate.changed(home)
        return { ok = true, kind = 'deed', home = home.id, label = home.label, name = ('%s %s'):format(player.first or '', player.last or ''), price = price, interior = home.interior, message = locale('deal.bought', home.label) }
    end)
end

-- ---- Renting ----

local function rent(source, home, agent)
    local player = Bridge.player(source)
    if not player or not home or home.status ~= 'live' then return { message = locale('error.retry') } end
    return Estate.lock({ 'home' .. home.id, 'person' .. player.id }, function()
        if not home.for_rent or home.lease then return { message = locale('deal.not_for_rent') } end
        if home.owner == player.id then return { message = locale('deal.own') } end
        local _, rented = count(player.id)
        if rented >= config.rentals then return { message = locale('deal.rent_limit', config.rentals) } end
        local weekly = home.rent
        if not Bridge.pay(source, 'bank', weekly, 'estate-deposit') then return { message = locale('error.money') } end
        local now = os.time()
        Estate.empty(home.id, locale('door.rented'))
        home.lease = { tenant = player.id, weekly = weekly, deposit = weekly, missed = 0, since = now, free_until = 0 }
        home.for_rent, home.for_sale, home.locked = false, false, true
        clearKeys(home)
        MySQL.insert.await('INSERT INTO eg_housing_leases (home, tenant, weekly, deposit, since) VALUES (?, ?, ?, ?, ?)', { home.id, player.id, weekly, weekly, now })
        MySQL.update.await('UPDATE eg_housing_homes SET for_rent = 0, for_sale = 0, locked = 1 WHERE id = ?', { home.id })
        Bridge.statement(player.id, locale('bank.deposit'), weekly, home.label, 'withdraw')
        Estate.log(home.id, player.id, 'rent', weekly, agent or '')
        -- What the owner left in the cupboards does not go to the tenant
        if home.owner then Estate.keepStash(home, home.owner) end
        if home.owner then Estate.tell(home.owner, locale('deal.rented_out', home.label), true) end
        leaveStarter(player.id)
        Estate.changed(home)
        return { ok = true, kind = 'lease', home = home.id, label = home.label, name = ('%s %s'):format(player.first or '', player.last or ''), price = weekly, interior = home.interior, message = locale('deal.rented', home.label) }
    end)
end

-- ends the lease. evicted: the deposit covers the debt first
function Estate.endLease(home, evicted)
    local lease = home.lease
    if not lease then return end
    Estate.empty(home.id, evicted and locale('door.evicted') or locale('door.moved_out'))
    local debt = Estate.settle(home, lease.tenant, lease.deposit)
    local back = lease.deposit - debt
    home.lease = nil
    if back > 0 then
        Bridge.credit(lease.tenant, back, 'estate-deposit')
        Bridge.statement(lease.tenant, locale('bank.deposit_back'), back, home.label, 'deposit')
    end
    Estate.keep(home, lease.tenant)
    Estate.tell(lease.tenant, evicted and locale('deal.evicted', home.label) or locale('deal.lease_over', home.label))
    Estate.log(home.id, lease.tenant, evicted and 'evict' or 'moveout', back)
    if home.starter then
        homes[home.id] = nil
        MySQL.query.await('DELETE FROM eg_housing_homes WHERE id = ?', { home.id })
        Estate.removed(home.id)
        for source in pairs(Bridge.players()) do Estate.refresh(source) end
        return
    end
    clearKeys(home)
    home.locked = true
    -- The city's homes go back to the market, an owner decides alone
    if not home.owner then home.for_rent, home.for_sale = true, true end
    MySQL.query.await('DELETE FROM eg_housing_leases WHERE home = ?', { home.id })
    MySQL.update.await('UPDATE eg_housing_homes SET locked = 1, for_sale = ?, for_rent = ? WHERE id = ?', { home.for_sale and 1 or 0, home.for_rent and 1 or 0, home.id })
    if home.owner then Estate.tell(home.owner, locale('deal.empty_again', home.label)) end
    Estate.changed(home)
end

local function atHome(source, home)
    local place = Estate.inside[source]
    return Estate.atDoor(source, home, 6.0) or place and place.id == home.id
end

lib.callback.register('eg-housing:deal', function(source, id, kind)
    local home = homes[math.tointeger(tonumber(id))]
    if not home or Estate.fast(source, 'deal', 1200) then return { message = locale('error.retry') } end
    if not atHome(source, home) then return { message = locale('error.far') } end
    if kind == 'loan' then return buy(source, home, nil, true) end
    return kind == 'buy' and buy(source, home) or kind == 'rent' and rent(source, home) or { message = locale('error.retry') }
end)

-- ---- An agent sells to someone next to them ----

lib.callback.register('eg-housing:offer', function(source, id, target, kind)
    local agent = Estate.agent(source, config.grade.sell)
    local home = homes[math.tointeger(tonumber(id))]
    target = math.tointeger(tonumber(target))
    if not agent or not home then return { message = locale('error.not_agent') } end
    if not target or target == source or not Bridge.player(target) or not atHome(source, home) or not atHome(target, home) then return { message = locale('deal.no_customer') } end
    if kind == 'buy' and not home.for_sale or kind == 'rent' and not home.for_rent or kind ~= 'buy' and kind ~= 'rent' then return { message = locale('error.retry') } end
    offers[target] = { home = home.id, kind = kind, agent = agent.id, till = GetGameTimer() + 90000, price = kind == 'buy' and home.price or home.rent }
    TriggerClientEvent('eg-housing:offered', target, { id = home.id, label = home.label, interior = home.interior, kind = kind, price = offers[target].price, agent = ('%s %s'):format(agent.first or '', agent.last or '') })
    return { ok = true, message = locale('deal.offered') }
end)

lib.callback.register('eg-housing:answer', function(source, yes)
    local offer = offers[source]
    offers[source] = nil
    if not offer then return { message = locale('deal.offer_over') } end
    if not yes then
        Estate.tell(offer.agent, locale('deal.refused'))
        return { ok = true }
    end
    local home = homes[offer.home]
    if GetGameTimer() > offer.till or not home or offer.price ~= (offer.kind == 'buy' and home.price or home.rent) then return { message = locale('deal.offer_over') } end
    if not atHome(source, home) then return { message = locale('error.far') } end
    local result = (offer.kind == 'buy' and buy or rent)(source, home, offer.agent)
    Estate.tell(offer.agent, result.ok and locale('deal.signed') or locale('deal.failed'), result.ok)
    return result
end)
AddEventHandler('playerDropped', function() offers[source] = nil end)

-- ---- What an owner can do with the home ----

lib.callback.register('eg-housing:list', function(source, id, kind, amount)
    local home, player = homes[id], Bridge.player(source)
    if not home or not player or home.owner ~= player.id or Estate.fast(source, 'list') then return { message = locale('error.not_yours') } end
    if kind == 'off' then
        home.for_sale, home.for_rent = false, false
    else
        amount = math.tointeger(tonumber(amount))
        if home.lease then return { message = locale('deal.has_tenant') } end
        if home.missed > 0 then return { message = locale('deal.has_debt') } end
        if kind == 'sale' then
            if os.time() - home.owned_at < config.cooldown * 86400 then return { message = locale('deal.too_soon', config.cooldown) } end
            local base = Estate.price(home.interior, home.zone, #home.garages)
            if not amount or amount < base * 0.3 or amount > base * 3 then return { message = locale('deal.bad_price', Estate.money(base * 0.3), Estate.money(base * 3)) } end
            if (home.loan or 0) > amount * (1 - config.dues) then return { message = locale('loan.too_low', Estate.money(home.loan)) } end
            home.price, home.for_sale = amount, true
        elseif kind == 'lease' then
            local base = Estate.price(home.interior, home.zone, #home.garages)
            if not amount or amount < base * config.rent.min or amount > base * config.rent.max then return { message = locale('deal.bad_price', Estate.money(base * config.rent.min), Estate.money(base * config.rent.max)) } end
            for _ in pairs(home.items) do return { message = locale('deal.empty_first') } end
            home.rent, home.for_rent = amount, true
        else
            return { message = locale('error.retry') }
        end
    end
    MySQL.update('UPDATE eg_housing_homes SET price = ?, rent = ?, for_sale = ?, for_rent = ? WHERE id = ?', { home.price, home.rent, home.for_sale and 1 or 0, home.for_rent and 1 or 0, id })
    Estate.changed(home)
    return { ok = true, message = kind == 'off' and locale('deal.off_market') or locale('deal.on_market') }
end)

-- Both sides can end a lease a week ahead
lib.callback.register('eg-housing:notice', function(source, id)
    local home, player = homes[id], Bridge.player(source)
    local lease = home and home.lease
    if not lease or not player or Estate.fast(source, 'notice') or (lease.tenant ~= player.id and home.owner ~= player.id) then return { message = locale('error.retry') } end
    if lease.ends_at then return { message = locale('deal.notice_given') } end
    lease.ends_at = os.time() + config.rent.notice * 86400
    MySQL.update('UPDATE eg_housing_leases SET ends_at = ? WHERE home = ?', { lease.ends_at, id })
    Estate.tell(lease.tenant == player.id and home.owner or lease.tenant, locale('deal.notice', home.label, config.rent.notice))
    Estate.changed(home, false)
    return { ok = true, message = locale('deal.notice', home.label, config.rent.notice) }
end)

function Estate.leases()
    local now = os.time()
    for _, home in pairs(homes) do
        if home.lease and home.lease.ends_at and home.lease.ends_at <= now then
            Estate.lock({ 'home' .. home.id }, function() Estate.endLease(home) return { ok = true } end)
        end
    end
end
