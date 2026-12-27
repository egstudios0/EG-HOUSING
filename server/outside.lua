-- Money and the street: instalments, auctions, giving a home away, pictures of a listing, walking into the garage, the agency and the admin screen.
local config = require 'shared.settings'
local homes, inside = Estate.homes, Estate.inside
local gifts = {}        -- [target] = { home, from, till }
local parked = {}       -- [source] = { id, back }

local function atHome(source, home)
    local place = inside[source]
    return Estate.atDoor(source, home, 6.0) or place and place.id == home.id
end

-- ---- Auctions of homes the city took back ----

local function saveAuction(home) MySQL.update.await('UPDATE eg_housing_homes SET auction = ?, for_sale = ?, for_rent = ? WHERE id = ?', { home.auction and json.encode(home.auction) or nil, home.for_sale and 1 or 0, home.for_rent and 1 or 0, home.id }) end

function Estate.auction(home)
    if not config.auction then return end
    home.for_sale, home.for_rent = false, false
    home.auction = { ends = os.time() + config.auction.hours * 3600, bid = math.floor(home.price * config.auction.start / 100 + 0.5) * 100 }
    saveAuction(home)
end

local function lowest(auction) return auction.by and math.ceil(auction.bid * (1 + config.auction.step)) or auction.bid end

lib.callback.register('eg-housing:bid', function(source, id, amount)
    local home, player = homes[math.tointeger(tonumber(id))], Bridge.player(source)
    amount = math.tointeger(tonumber(amount))
    if not home or not player or not home.auction or not amount or Estate.fast(source, 'bid', 800) then return { message = locale('error.retry') } end
    if not atHome(source, home) then return { message = locale('error.far') } end
    return Estate.lock({ 'home' .. home.id, 'person' .. player.id }, function()
        local auction = home.auction
        if not auction or auction.ends <= os.time() then return { message = locale('auction.over') } end
        if auction.by == player.id then return { message = locale('auction.leading') } end
        if amount < lowest(auction) or amount > 100000000 then return { message = locale('auction.low', Estate.money(lowest(auction))) } end
        if Estate.owned(player.id) >= config.limit then return { message = locale('deal.limit', config.limit) } end
        if not Bridge.pay(source, 'bank', amount, 'estate-bid') then return { message = locale('error.money') } end
        Bridge.statement(player.id, locale('auction.title'), amount, home.label, 'withdraw')
        if auction.by then
            Bridge.credit(auction.by, auction.bid, 'estate-bid-back')
            Bridge.statement(auction.by, locale('auction.title'), auction.bid, home.label, 'deposit')
            Estate.tell(auction.by, locale('auction.beaten', home.label, Estate.money(amount)))
        end
        auction.by, auction.bid = player.id, amount
        -- A late bid gives the others a few more minutes
        auction.ends = math.max(auction.ends, os.time() + 300)
        saveAuction(home)
        Estate.log(home.id, player.id, 'bid', amount)
        Estate.changed(home)
        return { ok = true, message = locale('auction.yours') }
    end)
end)

local function finish(home)
    local auction = home.auction
    home.auction = nil
    if auction.by and Estate.owned(auction.by) < config.limit then
        Estate.handOver(home, auction.by)
        Estate.log(home.id, auction.by, 'auction', auction.bid)
        Estate.tell(auction.by, locale('auction.won', home.label), true)
    else
        if auction.by then Bridge.credit(auction.by, auction.bid, 'estate-bid-back') end
        home.for_sale, home.for_rent = true, true
    end
    saveAuction(home)
    Estate.changed(home)
end
CreateThread(function()
    while true do
        Wait(20000)
        for _, home in pairs(homes) do
            if home.auction and home.auction.ends <= os.time() then Estate.lock({ 'home' .. home.id }, function() finish(home) return { ok = true } end) end
        end
    end
end)

-- ---- Giving a home to someone, and selling it to the city ----

local function free(home, player)
    if not home or not player or home.owner ~= player.id or home.starter then return locale('error.not_yours') end
    if home.lease then return locale('deal.has_tenant') end
    if home.missed > 0 then return locale('deal.has_debt') end
end

lib.callback.register('eg-housing:gift', function(source, id, target)
    local home, player = homes[math.tointeger(tonumber(id))], Bridge.player(source)
    target = math.tointeger(tonumber(target))
    local other = target and Bridge.player(target)
    local reason = free(home, player)
    if reason then return { message = reason } end
    if (home.loan or 0) > 0 then return { message = locale('loan.first') } end
    if not other or target == source or not Estate.near(target, GetEntityCoords(GetPlayerPed(source)), 6.0) or GetPlayerRoutingBucket(target) ~= GetPlayerRoutingBucket(source) or Estate.fast(source, 'gift', 3000) then return { message = locale('key.nobody') } end
    if Estate.owned(other.id) >= config.limit then return { message = locale('gift.limit') } end
    gifts[target] = { home = home.id, from = player.id, source = source, till = GetGameTimer() + 60000 }
    TriggerClientEvent('eg-housing:giftAsk', target, home.label)
    return { ok = true, message = locale('gift.asked') }
end)

lib.callback.register('eg-housing:giftAnswer', function(source, yes)
    local gift, player = gifts[source], Bridge.player(source)
    gifts[source] = nil
    if not gift or not player then return {} end
    if not yes then Estate.toast(gift.source, locale('gift.no')) return { ok = true } end
    local home = homes[gift.home]
    if GetGameTimer() > gift.till or not home then return { message = locale('deal.offer_over') } end
    return Estate.lock({ 'home' .. home.id, 'person' .. player.id }, function()
        if home.owner ~= gift.from or home.lease or home.missed > 0 or (home.loan or 0) > 0 or Estate.owned(player.id) >= config.limit then return { message = locale('deal.offer_over') } end
        Estate.empty(home.id, locale('door.sold'))
        Estate.keep(home, gift.from)
        Estate.handOver(home, player.id)
        Estate.log(home.id, player.id, 'gift', 0, gift.from)
        Estate.tell(gift.from, locale('gift.done', home.label), true)
        Estate.changed(home)
        return { ok = true, message = locale('gift.yours', home.label) }
    end)
end)

lib.callback.register('eg-housing:cityBuy', function(source, id)
    local home, player = homes[math.tointeger(tonumber(id))], Bridge.player(source)
    local reason = free(home, player)
    if reason then return { message = reason } end
    if os.time() - home.owned_at < config.cooldown * 86400 then return { message = locale('deal.too_soon', config.cooldown) } end
    return Estate.lock({ 'home' .. home.id, 'person' .. player.id }, function()
        if home.owner ~= player.id or home.lease then return { message = locale('error.retry') } end
        local worth = math.floor(Estate.price(home.interior, home.zone, #home.garages) * config.recover)
        local rest = math.max(0, worth - (home.loan or 0) - Estate.settle(home, player.id, worth))
        Estate.empty(home.id, locale('door.sold'))
        Estate.keep(home, player.id)
        Estate.toCity(home)
        Bridge.credit(player.id, rest, 'estate-sold')
        Bridge.statement(player.id, locale('bank.sold'), rest, home.label, 'deposit')
        Estate.log(home.id, player.id, 'citybuy', rest)
        Estate.changed(home)
        return { ok = true, message = locale('deal.sold', home.label, Estate.money(rest)) }
    end)
end)

-- ---- Picture of a listing, taken by an agent in front of the home ----

RegisterNetEvent('eg-housing:listingPhoto', function(id, image)
    local source = source
    local home = homes[math.tointeger(tonumber(id))]
    if not home or not Estate.agent(source, config.grade.sell) or type(image) ~= 'string' or #image < 1000 or #image > 160000 or image:find('[^%w%+/=]') or not Estate.near(source, home.door, 60.0) or Estate.fast(source, 'photo', 3000) then return end
    MySQL.prepare('INSERT INTO eg_housing_photos (home, image) VALUES (?, ?) ON DUPLICATE KEY UPDATE image = VALUES(image)', { home.id, image })
    home.photo = true
    Estate.changed(home)
    Estate.toast(source, locale('photo.listing_done'), true)
end)
lib.callback.register('eg-housing:photoOf', function(source, id)
    local home = homes[math.tointeger(tonumber(id))]
    if not home or not home.photo or Estate.fast(source, 'photoOf', 150) then return end
    return MySQL.scalar.await('SELECT image FROM eg_housing_photos WHERE home = ?', { home.id })
end)

-- ---- Walking into the garage ----

local function comeOut(source)
    if not parked[source] then return end
    parked[source] = nil
    Bridge.setBucket(source, 0)
end
lib.callback.register('eg-housing:garageIn', function(source, id)
    local home, player = homes[math.tointeger(tonumber(id))], Bridge.player(source)
    if not home or not player or inside[source] or parked[source] or #home.garages == 0 or Estate.sealed(home) or not Estate.can(home, player.id, 'garage') then return { message = locale('garage.no') } end
    if not Estate.atDoor(source, home) or Bridge.unable(source) then return { message = locale('error.far') } end
    parked[source] = { id = home.id }
    Bridge.setBucket(source, config.bucket + 20000 + home.id)
    return { ok = true, cars = Bridge.parkedList(Estate.garageName(home)), door = home.door, spots = home.garages, name = Estate.garageName(home) }
end)
lib.callback.register('eg-housing:garageOut', function(source) comeOut(source) return { ok = true } end)
AddEventHandler('playerDropped', function() parked[source], gifts[source] = nil, nil end)
Bridge.onUnload(function(source) comeOut(source) end)

-- ---- The agency: what the team earned this week and what is left to do ----

lib.callback.register('eg-housing:agency', function(source)
    if not Estate.agent(source, config.grade.sell) then return end
    local team, sum, sales = {}, 0, 0
    for _, row in ipairs(MySQL.query.await('SELECT citizenid, MAX(detail) AS name, COUNT(*) AS sales, SUM(amount) AS earned FROM eg_housing_log WHERE action = ? AND created_at > NOW() - INTERVAL 7 DAY GROUP BY citizenid ORDER BY earned DESC LIMIT 12', { 'commission' })) do
        local earned, count = math.floor(tonumber(row.earned) or 0), math.floor(tonumber(row.sales) or 0)
        team[#team + 1] = { name = row.name, sales = count, earned = earned }
        sum, sales = sum + earned, sales + count
    end
    local work = { drafts = 0, open = 0, plain = 0, auctions = 0 }
    for _, home in pairs(homes) do
        if home.status == 'draft' then work.drafts = work.drafts + 1
        elseif home.status == 'live' and not home.starter then
            if home.auction then work.auctions = work.auctions + 1 end
            if not Estate.resident(home) then
                work.open = work.open + 1
                if not home.photo then work.plain = work.plain + 1 end
            end
        end
    end
    return { team = team, earned = sum, sales = sales, work = work }
end)

-- ---- Admin screen ----

local function names(ids)
    local list = {}
    if #ids == 0 then return list end
    local marks = {}
    for i = 1, #ids do marks[i] = '?' end
    for _, row in ipairs(MySQL.query.await(('SELECT citizenid, charinfo FROM players WHERE citizenid IN (%s)'):format(table.concat(marks, ',')), ids)) do
        local ok, info = pcall(json.decode, row.charinfo)
        list[row.citizenid] = ok and type(info) == 'table' and ('%s %s'):format(info.firstname or '', info.lastname or '') or row.citizenid
    end
    return list
end

local function admin(source) return IsPlayerAceAllowed(source, 'command.' .. config.commands.admin) end

local function overview()
    local ids, seen, list = {}, {}, {}
    local function want(id) if id and not seen[id] then seen[id] = true ids[#ids + 1] = id end end
    for _, home in pairs(homes) do want(home.owner) want(home.lease and home.lease.tenant) end
    local known = names(ids)
    for id, home in pairs(homes) do
        if home.status ~= 'preview' then
            local count = Estate.count(home)
            list[#list + 1] = { id = id, label = home.label, status = home.status, interior = home.interior, price = home.price, owner = home.owner and (known[home.owner] or home.owner), tenant = home.lease and (known[home.lease.tenant] or home.lease.tenant), missed = Estate.missed(home), sealed = Estate.sealed(home), auction = home.auction ~= nil, starter = home.starter, items = count, people = #Estate.people(id) }
        end
    end
    table.sort(list, function(a, b) return a.id > b.id end)
    return list
end

lib.addCommand(config.commands.admin, { help = locale('command.admin'), restricted = config.admin }, function(source)
    if source > 0 then TriggerClientEvent('eg-housing:admin', source, overview()) end
end)

lib.callback.register('eg-housing:adminLog', function(source, id)
    if not admin(source) then return {} end
    local rows = MySQL.query.await('SELECT citizenid, action, amount, detail, UNIX_TIMESTAMP(created_at) AS at FROM eg_housing_log WHERE home = ? ORDER BY id DESC LIMIT 60', { math.tointeger(tonumber(id)) or 0 })
    local ids, seen = {}, {}
    for _, row in ipairs(rows) do if row.citizenid ~= '' and not seen[row.citizenid] then seen[row.citizenid] = true ids[#ids + 1] = row.citizenid end end
    local known = names(ids)
    for _, row in ipairs(rows) do row.name = known[row.citizenid] or row.citizenid end
    return rows
end)

lib.callback.register('eg-housing:adminDo', function(source, id, action)
    local home = homes[math.tointeger(tonumber(id))]
    if not admin(source) or not home then return { message = locale('error.retry') } end
    local who = Bridge.player(source)
    if action == 'go' then
        if inside[source] then return { message = locale('error.retry') } end
        return { ok = true, door = home.door }
    end
    return Estate.lock({ 'home' .. home.id }, function()
        if action == 'debt' then
            MySQL.update.await('UPDATE eg_housing_bills SET paid = 1 WHERE home = ? AND paid = 0', { home.id })
            home.missed = 0
            MySQL.update.await('UPDATE eg_housing_homes SET missed = 0 WHERE id = ?', { home.id })
            if home.lease then
                home.lease.missed = 0
                MySQL.update.await('UPDATE eg_housing_leases SET missed = 0 WHERE home = ?', { home.id })
            end
        elseif action == 'free' then
            if home.starter then return { message = locale('error.retry') } end
            if home.lease then Estate.endLease(home) end
            if home.owner then
                Estate.empty(home.id, locale('door.sold'))
                Estate.keep(home, home.owner)
                Estate.toCity(home)
            end
        else
            return { message = locale('error.retry') }
        end
        Estate.log(home.id, who and who.id, 'admin', 0, action)
        Estate.changed(home)
        return { ok = true, message = locale('admin.done'), homes = overview() }
    end)
end)
