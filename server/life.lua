-- Living: rest, cooking, music, games, parties, letters and the climate.
local config = require 'shared.settings'
local catalog = require 'data.catalog'
local homes, inside = Estate.homes, Estate.inside
local cooking = {}

local function here(source)
    local place = inside[source]
    if place and not place.visit and not place.watch then return homes[place.id], place end
end
local function piece(home, id, use)
    local item = home and home.items[math.tointeger(tonumber(id))]
    if item and item.placed and catalog.items[item.model].use == use then return item end
end
local function tell(home, name, ...) for _, source in ipairs(Estate.people(home.id)) do TriggerClientEvent(name, source, home.id, ...) end end

-- ---- Rest: a bed every ten seconds, a bath once ----

lib.callback.register('eg-housing:rest', function(source, id)
    local home = here(source)
    if not home or not piece(home, id, 'sleep') or Estate.fast(source, 'rest', 9000) then return {} end
    Bridge.calm(source, config.rest.bed * (Estate.living(home).climate and 1.5 or 1))
    return { ok = true, health = config.rest.health }
end)

lib.callback.register('eg-housing:bathe', function(source, id)
    local home = here(source)
    if not home or not piece(home, id, 'bathe') or Estate.fast(source, 'bathe', 60000) then return { message = locale('life.clean_already') } end
    Bridge.calm(source, config.rest.bath)
    return { ok = true, message = locale('life.fresh') }
end)

-- ---- Cooking ----

lib.callback.register('eg-housing:cookStart', function(source, id, index)
    local home = here(source)
    local dish = config.dishes[math.tointeger(index)]
    if not home or not piece(home, id, 'cook') or not dish or Bridge.unable(source) then return { message = locale('error.retry') } end
    if not Estate.powered(home) then return { message = locale('guard.no_power') } end
    if dish.needs and Inventory.count(source, dish.needs[1]) < dish.needs[2] then return { message = locale('life.missing') } end
    if not Inventory.canCarry(source, dish.item, dish.count or 1) then return { message = locale('life.full') } end
    if Bridge.money(source, 'cash') < (dish.cost or 0) then return { message = locale('error.money') } end
    cooking[source] = { index = index, at = GetGameTimer(), id = home.id }
    return { ok = true, time = dish.time }
end)

lib.callback.register('eg-housing:cookDone', function(source)
    local try = cooking[source]
    cooking[source] = nil
    local home = here(source)
    local dish = try and config.dishes[try.index]
    if not dish or not home or home.id ~= try.id or GetGameTimer() - try.at < dish.time - 500 then return { message = locale('error.retry') } end
    if not Inventory.canCarry(source, dish.item, dish.count or 1) then return { message = locale('life.full') } end
    if (dish.cost or 0) > 0 and not Bridge.pay(source, 'cash', dish.cost, 'estate-food') then return { message = locale('error.money') } end
    if dish.needs and not Inventory.remove(source, dish.needs[1], dish.needs[2]) then return { message = locale('life.missing') } end
    Inventory.add(source, dish.item, dish.count or 1)
    return { ok = true, message = locale('life.cooked') }
end)

-- ---- Music: one player at a time for every home ----

local function play(home, music)
    home.music = music
    tell(home, 'eg-housing:music', Estate.music(home))
end
-- What plays, with the seconds it already runs
function Estate.music(home)
    local music = home.music
    if not music then return end
    return { id = music.id, track = music.track, url = music.url, title = music.title, volume = music.volume, passed = os.time() - music.at }
end

local function speaker(source, id)
    local home = here(source)
    local item = piece(home, id, 'music')
    if item and Estate.powered(home) and not Estate.fast(source, 'music', 300) then return home, item end
end
local function loudness(value) return math.max(1, math.min(100, math.floor(tonumber(value) or config.music.volume))) end

lib.callback.register('eg-housing:music', function(source, id, track)
    local home, item = speaker(source, id)
    track = math.tointeger(track)
    if not home or not track or track < 0 or track > 4 then return {} end
    play(home, track > 0 and { id = item.id, track = track, volume = home.music and home.music.volume or config.music.volume, at = os.time() } or nil)
    return { ok = true, music = Estate.music(home) }
end)

lib.callback.register('eg-housing:musicVolume', function(source, id, volume)
    local home = here(source)
    if not home or not piece(home, id, 'music') or not home.music or Estate.fast(source, 'volume', 150) then return {} end
    home.music.volume = loudness(volume)
    tell(home, 'eg-housing:musicVolume', home.music.volume)
    return { ok = true }
end)

-- Only links to the sites of config.lua, so nobody can send the players to a page of their own
local function clean(url)
    if type(url) ~= 'string' or #url > 300 then return end
    url = url:match('^%s*(.-)%s*$')
    if url:find('[%s%c"\'<>\\`{}]') then return end
    local host = url:match('^https?://([%w%.%-]+)[:/]') or url:match('^https?://([%w%.%-]+)$')
    if not host then return end
    host = host:lower()
    for _, site in ipairs(Bridge.musicSites()) do
        site = site:lower()
        if host == site or host:sub(-#site - 1) == '.' .. site then return url end
    end
end

local function nameOf(url, done)
    local page = (url:find('youtube%.com') or url:find('youtu%.be')) and 'https://www.youtube.com/oembed?format=json&url=' or url:find('soundcloud%.com') and 'https://soundcloud.com/oembed?format=json&url='
    if not page then return end
    PerformHttpRequest(page .. url:gsub('[^%w%-_%.~]', function(c) return ('%%%02X'):format(c:byte()) end), function(status, body)
        local ok, data = pcall(json.decode, status == 200 and body or 'null')
        if ok and type(data) == 'table' and type(data.title) == 'string' then local title = data.title:gsub('[%c<>]', ' ')
            if utf8.len(title) and utf8.len(title) > 80 then title = title:sub(1, utf8.offset(title, 81) - 1) end
            done(title)
         end
    end)
end

lib.callback.register('eg-housing:musicLink', function(source, id, url, volume)
    if #Bridge.musicSites() == 0 then return { message = locale('track.no_script') } end
    local home, item = speaker(source, id)
    if not home then return { message = locale('error.retry') } end
    url = clean(url)
    if not url then return { message = locale('track.bad_link', table.concat(Bridge.musicSites(), ', ')) } end
    if Estate.fast(source, 'link', 2000) then return { message = locale('error.busy') } end
    local live = Estate.living(home)
    live.songs = live.songs or {}
    local song
    for i, old in ipairs(live.songs) do if old.url == url then song = table.remove(live.songs, i) break end end
    song = song or { url = url }
    table.insert(live.songs, 1, song)
    live.songs[7] = nil
    Estate.touch(home)
    play(home, { id = item.id, url = url, title = song.title, volume = volume and loudness(volume) or home.music and home.music.volume or config.music.volume, at = os.time() })
    if not song.title then
        nameOf(url, function(title)
            song.title = title
            Estate.touch(home)
            if home.music and home.music.url == url then
                home.music.title = title
                tell(home, 'eg-housing:musicTitle', title)
            end
        end)
    end
    return { ok = true, music = Estate.music(home), songs = live.songs }
end)

-- ---- Darts and the arcade: the best five of every home ----

lib.callback.register('eg-housing:score', function(source, id, kind, points)
    local home, player = here(source), Bridge.player(source)
    points = math.tointeger(points)
    if not home or not player or (kind ~= 'dart' and kind ~= 'arcade') or not piece(home, id, kind) or not points or points < 0 or points > (kind == 'dart' and 180 or 5000) or Estate.fast(source, 'score', kind == 'dart' and 2500 or 4000) then return {} end
    local live = Estate.living(home)
    live.scores[kind] = live.scores[kind] or {}
    local list, name = live.scores[kind], ('%s %s'):format(player.first or '', (player.last or ''):sub(1, 1))
    list[#list + 1] = { name = name, points = points }
    table.sort(list, function(a, b) return a.points > b.points end)
    list[6] = nil
    Estate.touch(home)
    for _, target in ipairs(Estate.people(home.id)) do if target ~= source then Estate.toast(target, locale('life.scored', name, points), true) end end
    return { ok = true, scores = list }
end)

lib.callback.register('eg-housing:scores', function(source, kind)
    local home = here(source)
    return home and Estate.living(home).scores[kind] or {}
end)

-- ---- Parties ----

local function lodger(source, id)
    local home, player = homes[math.tointeger(tonumber(id))], Bridge.player(source)
    if home and home.status == 'live' and player and Estate.role(home, player.id) then return home, player end
end

lib.callback.register('eg-housing:party', function(source, id, on)
    local home = lodger(source, id)
    if not home or Estate.sealed(home) or Estate.fast(source, 'party', 1000) then return { message = locale('error.not_yours') } end
    home.party = on and os.time() + config.party.hours * 3600 or nil
    home.partySince, home.complained = on and os.time() or nil, nil
    Estate.changed(home)
    return { ok = true, message = on and locale('life.party_on', config.party.hours) or locale('life.party_off') }
end)
function Estate.party(home) return home.party ~= nil and home.party > os.time() end

CreateThread(function()
    while true do
        Wait(60000)
        for _, home in pairs(homes) do
            if home.party and home.party <= os.time() then
                home.party = nil
                Estate.changed(home)
            elseif home.party and not home.complained and os.time() - home.partySince > config.party.quiet * 60 and #Estate.people(home.id) >= config.party.guests then
                local hour = Bridge.hour(inside)
                if hour >= 23 or hour < 7 then
                    home.complained = true
                    Bridge.dispatch(locale('life.noise', home.label), vec3(home.door.x, home.door.y, home.door.z))
                    Estate.tell(Estate.resident(home), locale('life.noise_told', home.label))
                end
            end
        end
    end
end)

-- ---- Letters ----

lib.callback.register('eg-housing:letter', function(source, id, text)
    local home, player = homes[math.tointeger(tonumber(id))], Bridge.player(source)
    if not home or not player or not Estate.resident(home) or not Estate.atDoor(source, home) or type(text) ~= 'string' or Estate.fast(source, 'letter', 15000) then return { message = locale('error.retry') } end
    text = text:gsub('[%c<>]', ' '):match('^%s*(.-)%s*$')
    if text == '' or not utf8.len(text) then return { message = locale('life.letter_empty') } end
    if utf8.len(text) > 200 then text = text:sub(1, utf8.offset(text, 201) - 1) end
    local live = Estate.living(home)
    if #live.letters >= 10 then return { message = locale('life.box_full') } end
    live.letters[#live.letters + 1] = { at = os.time(), text = text }
    Estate.touch(home)
    Estate.log(home.id, player.id, 'letter', 0, text)
    Estate.tell(Estate.resident(home), locale('life.letter_came', home.label), true)
    return { ok = true, message = locale('life.letter_left') }
end)

lib.callback.register('eg-housing:letterDrop', function(source, id, index)
    local home = lodger(source, id)
    index = math.tointeger(index)
    if not home or not index or not Estate.living(home).letters[index] then return {} end
    table.remove(home.live.letters, index)
    Estate.touch(home)
    return { ok = true }
end)

-- ---- Climate and the doorbell ----

lib.callback.register('eg-housing:climate', function(source, id, on)
    local home = lodger(source, id)
    if not home then return {} end
    Estate.living(home).climate = on == true
    Estate.touch(home)
    return { ok = true }
end)
lib.callback.register('eg-housing:blinds', function(source, id, on)
    local home = lodger(source, id)
    if not home then return {} end
    Estate.living(home).blinds = on == true
    Estate.touch(home)
    tell(home, 'eg-housing:blinds', on == true)
    return { ok = true }
end)
lib.callback.register('eg-housing:chime', function(source, id, number)
    local home = lodger(source, id)
    number = math.tointeger(number)
    if not home or not number or number < 1 or number > 4 then return {} end
    Estate.living(home).chime = number
    Estate.touch(home)
    return { ok = true }
end)

AddEventHandler('playerDropped', function() cooking[source] = nil end)
