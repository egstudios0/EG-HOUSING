-- Other floors and walls: the textures of the home's own coverings are replaced while someone is inside.
local finishes = require 'data.finishes'
local worn = {}         -- [from] = { to, base, text, names }
local token = 0

local function takeOff(from)
    local old = worn[from]
    if not old then return end
    worn[from] = nil
    for own in pairs(old.names) do RemoveReplaceTexture(old.base, own) end
    SetStreamedTextureDictAsNoLongerNeeded(old.text)
end

local function load(name)
    RequestStreamedTextureDict(name, false)
    local limit = GetGameTimer() + 6000
    while not HasStreamedTextureDictLoaded(name) do
        if GetGameTimer() > limit then return false end
        Wait(20)
    end
    return true
end

-- looks: { [own covering] = new covering }
function DressHome(looks)
    local home = InHome()
    token = token + 1
    local mine = token
    looks = looks or {}
    for from, old in pairs(worn) do if looks[from] ~= old.to then takeOff(from) end end
    for from, to in pairs(looks) do
        if not worn[from] and finishes.surface(home.interior, from) and finishes.names[to] then
            local text, wide = finishes.textures(from, to)
            local base, tail = 'le_t_' .. from, wide and '_w' or ''
            local ready = load(base) and load(text)
            SetStreamedTextureDictAsNoLongerNeeded(base) -- the home itself keeps it
            if token ~= mine or InHome() ~= home then return SetStreamedTextureDictAsNoLongerNeeded(text) end
            if ready then
                local names = {}
                for _, kind in ipairs({ '', '_n', '_s' }) do
                    local own = ('le_%s%s'):format(from, kind)
                    names[own] = true
                    AddReplaceTexture(base, own, text, ('le_%s%s%s'):format(to, tail, kind))
                end
                worn[from] = { to = to, base = base, text = text, names = names }
            end
        end
    end
end

function UndressHome()
    token = token + 1
    for from in pairs(worn) do takeOff(from) end
end

RegisterNetEvent('eg-housing:finish', function(id, looks)
    local home = InHome()
    if not home or home.id ~= id then return end
    home.scene.finish = looks
    DressHome(looks)
end)

-- Shows a covering for a few seconds before it is bought
function TryFinish(from, to, back)
    local home = InHome()
    if not home then return back() end
    local looks = {}
    for own, new in pairs(home.scene.finish or {}) do looks[own] = new end
    looks[from] = to ~= from and to or nil
    DressHome(looks)
    local till = GetGameTimer() + 12000
    UI('hint', { text = locale('finish.back') })
    while GetGameTimer() < till and InHome() == home do
        DisableControlAction(0, 73, true)
        if IsDisabledControlJustPressed(0, 73) then break end
        Wait(0)
    end
    UI('hint')
    if InHome() ~= home then return end
    DressHome(home.scene.finish)
    back()
end

AddEventHandler('onResourceStop', function(resource) if resource == cache.resource then UndressHome() end end)
