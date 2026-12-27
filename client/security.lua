-- Burglaries, the camera, the siren and the hidden compartment.
local config = require 'shared.settings'

local function working(time, text, dict, clip, flag)
    return lib.progressCircle({ duration = time, label = text, position = 'bottom', canCancel = true, disable = { move = true, car = true, combat = true }, anim = { dict = dict, clip = clip, flag = flag or 1 } })
end

function CanPick() return Inventory.has(config.robbery.tool) end

function PickLock(id)
    local start = Call('robStart', id)
    if not start.ok then return end
    local home, before = Homes[id], GetGameTimer()
    TaskTurnPedToFaceCoord(cache.ped, home.door.x, home.door.y, home.door.z, 600)
    lib.requestAnimDict('veh@break_in@0h@p_m_one@')
    TaskPlayAnim(cache.ped, 'veh@break_in@0h@p_m_one@', 'low_force_entry_ds', 4.0, -4.0, -1, 17, 0.0, false, false, false)
    local steps = {}
    for i = 1, start.rounds do steps[i] = i > 3 and 'hard' or i > 1 and 'medium' or 'easy' end
    local won = lib.skillCheck(steps, { 'e' })
    local left = start.time - (GetGameTimer() - before)
    if won and left > 0 then won = working(left, locale('rob.opening'), 'veh@break_in@0h@p_m_one@', 'low_force_entry_ds', 17) end
    ClearPedTasks(cache.ped)
    local result = Call('robDone', won == true)
    if result.ok then
        Toast(locale('rob.inside', config.robbery.kinds))
        EnterWith(result)
    end
end

function Loot(item, safe)
    local start = Call('lootStart', item.id)
    if not start.ok then return end
    Call('lootDone', working(start.time, locale(safe and 'rob.cracking' or 'rob.searching'), safe and 'mini@safe_cracking' or 'mini@repair', safe and 'dial_turn_anti_fast_3' or 'fixing_a_ped') == true)
end

function OpenHide(police)
    if police and not working(9000, locale('guard.looking'), 'mini@repair', 'fixing_a_ped') then return end
    local result = Call('hide')
    if result.ok then Inventory.open(result.stash) end
end

-- The siren is heard around the home, and inside it
RegisterNetEvent('eg-housing:siren', function(id, seconds)
    local home = Homes[id]
    if not home then return end
    local till = GetGameTimer() + seconds * 1000
    while GetGameTimer() < till do
        local mine = InHome()
        local away = mine and (mine.id == id and 0.0 or 999.0) or #(GetEntityCoords(cache.ped) - vec3(home.door.x, home.door.y, home.door.z))
        UI('sound', { name = 'siren', volume = math.max(0.0, 1.0 - away / 70.0) ^ 2 })
        Wait(500)
    end
    UI('sound', { name = 'siren', volume = 0 })
end)

-- ---- The camera: hangs in a corner of the biggest rooms ----

function Watch(home)
    local views = {}
    for _, room in ipairs(home.data.rooms) do
        if room[3] * room[4] > 6.0 then
            views[#views + 1] = { from = Inside(room[1] + 0.35, room[2] + 0.35, home.data.height - 0.3), to = Inside(room[1] + room[3] * 0.7, room[2] + room[4] * 0.7, 0.6) }
        end
    end
    local index, camera = 1, CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    local function aim()
        local view = views[index]
        SetCamCoord(camera, view.from.x, view.from.y, view.from.z)
        PointCamAtCoord(camera, view.to.x, view.to.y, view.to.z)
        SetFocusPosAndVel(view.from.x, view.from.y, view.from.z, 0.0, 0.0, 0.0)
    end
    aim()
    SetCamFov(camera, 78.0)
    RenderScriptCams(true, false, 0, true, false)
    SetTimecycleModifier('scanline_cam_cheap')
    SetTimecycleModifierStrength(0.8)
    UI('hint', { text = locale('guard.watch_help') })
    while InHome() == home and not IsEntityDead(cache.ped) do
        DisableAllControlActions(0)
        HideHudAndRadarThisFrame()
        if IsDisabledControlJustPressed(0, 73) then break end
        if IsDisabledControlJustPressed(0, 22) then
            index = index % #views + 1
            aim()
        end
        Wait(0)
    end
    UI('hint')
    ClearTimecycleModifier()
    ClearFocus()
    RenderScriptCams(false, false, 0, true, false)
    DestroyCam(camera, false)
    if InHome() == home then LeaveHome() end
end
