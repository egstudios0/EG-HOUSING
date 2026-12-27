-- Beds, baths, cooking, music, games and letters.
local config = require 'shared.settings'

-- ---- A small list to choose from ----

local waiting
function Choose(title, rows)
    waiting = promise.new()
    Focus(true)
    UI('choose', { title = title, rows = rows })
    local answer = Citizen.Await(waiting)
    waiting = nil
    Focus(false)
    return answer
end
RegisterNUICallback('chosen', function(data, cb) cb('ok') if waiting then waiting:resolve(data.value) end end)

-- ---- Rest ----

function Resting(item, active)
    CreateThread(function()
        while active() do
            for _ = 1, 20 do
                Wait(500)
                if not active() then return end
            end
            local result = lib.callback.await('eg-housing:rest', false, item.id) or {}
            local ped = cache.ped
            if result.ok and not IsEntityDead(ped) then SetEntityHealth(ped, math.min(GetEntityMaxHealth(ped), GetEntityHealth(ped) + result.health)) end
        end
    end)
end

function Bathe(item)
    UI('sound', { name = 'water', volume = 0.6 })
    local done = lib.progressCircle({ duration = 9000, label = locale('life.bathing'), position = 'bottom', canCancel = true, disable = { move = true, combat = true }, anim = { dict = 'mp_safehouseshower@male@', clip = 'male_shower_idle_b', flag = 1 } })
    UI('sound', { name = 'water', volume = 0 })
    if not done then return end
    ClearPedBloodDamage(cache.ped)
    ClearPedEnvDirt(cache.ped)
    ResetPedVisibleDamage(cache.ped)
    Call('bathe', item.id)
end

-- ---- Cooking ----

local function label(name)
    return Inventory.label(name)
end

function Cook(item)
    local rows = {}
    for i, dish in ipairs(config.dishes) do
        local need = dish.needs and ('%dx %s'):format(dish.needs[2], label(dish.needs[1])) or dish.cost and ('$%d'):format(dish.cost) or ''
        rows[i] = { value = i, label = label(dish.item), text = need }
    end
    local index = Choose(locale('use.cook'), rows)
    if not index then return end
    local start = Call('cookStart', item.id, index)
    if not start.ok then return end
    if lib.progressCircle({ duration = start.time, label = locale('use.cooking'), position = 'bottom', canCancel = true, disable = { move = true, combat = true }, anim = { dict = 'amb@prop_human_bbq@male@base', clip = 'base', flag = 1 } }) then Call('cookDone') end
end

-- ---- Music ----

local function link()
    local sites = table.concat(Bridge.musicSites(), ', ')
    local answer = lib.inputDialog(locale('track.title'), { { type = 'input', label = locale('track.link'), description = sites, placeholder = 'https://', required = true, max = 300 } })
    return answer and answer[1]
end

function PickMusic(item)
    local home = InHome()
    local rows = {}
    if #Bridge.musicSites() > 0 then rows[1] = { value = 9, label = locale('track.play_link'), text = '' } end
    for i = 1, 4 do rows[#rows + 1] = { value = i, label = locale('track.' .. i), text = '' } end
    if home.scene.music then rows[#rows + 1] = { value = 0, label = locale('track.stop'), text = '' } end
    local track = Choose(locale('track.title'), rows)
    if track == 9 then
        local url = link()
        if url then Call('musicLink', item.id, url) end
    elseif track then
        lib.callback.await('eg-housing:music', false, item.id, track)
    end
end

local function scene(id)
    local home = InHome()
    return home and home.id == id and home.scene
end
RegisterNetEvent('eg-housing:music', function(id, music)
    local now = scene(id)
    if now then now.music, now.heard = music, GetGameTimer() end
end)
RegisterNetEvent('eg-housing:musicVolume', function(id, volume)
    local now = scene(id)
    if now and now.music then now.music.volume = volume end
    if now and now.music and now.music.url then Music.volume(volume / 100) end
end)
RegisterNetEvent('eg-housing:musicTitle', function(id, title)
    local now = scene(id)
    if now and now.music then now.music.title = title UI('changed', {}) end
end)

-- The songs of the script and direct links come from the page, which hears only what this tells it. Other links go to the sound script
CreateThread(function()
    local paged, linked, builtin
    while true do
        Wait(300)
        local home = InHome()
        local music = home and home.power and not home.watch and home.scene.music
        local item = music and home.items[music.id]
        local at = item and item.placed ~= false and Inside(item.x, item.y, item.z)
        if at and music.url then
            if linked ~= music then
                linked = music
                local passed = (music.passed or 0) + (GetGameTimer() - (home.scene.heard or GetGameTimer())) / 1000
                builtin = Music.play(('eg_housing_%d'):format(home.id), music.url, at + vec3(0.0, 0.0, 0.4), music.volume / 100, passed)
            end
        elseif linked then
            linked, builtin = nil, nil
            Music.stop()
        end
        if at and (music.track or builtin) then
            paged = true
            local away = #(GetEntityCoords(cache.ped) - at)
            UI('music', { track = music.track, url = builtin and music.url or nil, passed = music.passed, volume = math.max(0.0, 1.0 - away / config.music.range) ^ 1.5 * music.volume / 50 })
        elseif paged then
            paged = nil
            UI('music')
        end
    end
end)

-- ---- Games ----

local playing
function Play(item, kind)
    playing = { item = item, kind = kind }
    Focus(true)
    UI('game', { kind = kind, scores = lib.callback.await('eg-housing:scores', false, kind) or {} })
end
RegisterNUICallback('score', function(data, cb)
    if not playing then return cb({}) end
    cb(lib.callback.await('eg-housing:score', false, playing.item.id, playing.kind, data.points) or {})
end)
RegisterNUICallback('played', function(_, cb)
    cb('ok')
    playing = nil
    Focus(false)
end)

-- ---- Letters ----

function WriteLetter(id)
    local answer = lib.inputDialog(locale('life.letter'), { { type = 'textarea', label = locale('life.letter_text'), required = true, max = 200, autosize = true } })
    if answer and answer[1] then Call('letter', id, answer[1]) end
end
