-- Plays a link from a speaker in a home. Every player in the home runs this on his own, the server only tells what plays.
-- Ready: xsound, mx-surround, evo_sound, msk_sounds, high_3dsounds and the page of this script ('builtin', direct links only).
-- For any other script set music.script = 'custom' in config.lua and fill in the three functions of "custom" below.
local config = require 'shared.settings'
Music = {}

-- mx-surround and evo_sound answer to the exports of xsound, msk_sounds has the same functions under its own name
local LIKE_XSOUND = { xsound = 'xsound', ['mx-surround'] = 'xsound', evo_sound = 'xsound', msk_sounds = 'msk_sounds' }

local custom = {
    -- volume is 0.0 to 1.0, range in meters, passed: seconds the song already plays for the others
    play = function(name, url, at, volume, range, passed) end,
    volume = function(name, volume) end,
    stop = function(name) end,
}

local playing           -- { name, script, sound }

---@return boolean builtin the page has to be told the distance itself
function Music.play(name, url, at, volume, passed)
    Music.stop()
    local script, range = Bridge.musicScript(), config.music.range
    playing = { name = name, script = script }
    local mine = playing
    local ok, problem = pcall(function()
        local like = LIKE_XSOUND[script]
        if like then
            exports[like]:PlayUrlPos(name, url, volume, at, true)
            exports[like]:Distance(name, range)
            exports[like]:setVolumeMax(name, volume)
            -- Someone who comes in later hears the same part of the song
            if (passed or 0) > 4 then
                CreateThread(function()
                    local since = GetGameTimer()
                    for _ = 1, 30 do
                        Wait(500)
                        if playing ~= mine then return end
                        local ready, on = pcall(function() return exports[like]:isPlaying(name) end)
                        if ready and on then
                            pcall(function() exports[like]:setTimeStamp(name, math.floor(passed + (GetGameTimer() - since) / 1000)) end)
                            return
                        end
                    end
                end)
            end
        elseif script == 'high_3dsounds' then
            mine.sound = exports.high_3dsounds:Play3DPos(name, at, range, url, volume, true)
        elseif script == 'custom' then
            custom.play(name, url, at, volume, range, passed)
        end
    end)
    if not ok then lib.print.warn(('music: %s could not play the link: %s'):format(script, problem)) end
    return script == 'builtin'
end

function Music.volume(volume)
    if not playing then return end
    local like = LIKE_XSOUND[playing.script]
    pcall(function()
        if like then exports[like]:setVolumeMax(playing.name, volume)
        elseif playing.script == 'high_3dsounds' and playing.sound then playing.sound.modify('volume', volume)
        elseif playing.script == 'custom' then custom.volume(playing.name, volume) end
    end)
end

function Music.stop()
    local old = playing
    playing = nil
    if not old then return end
    local like = LIKE_XSOUND[old.script]
    pcall(function()
        if like then exports[like]:Destroy(old.name)
        elseif old.script == 'high_3dsounds' and old.sound then old.sound.destroy()
        elseif old.script == 'custom' then custom.stop(old.name) end
    end)
end

AddEventHandler('onResourceStop', function(resource) if resource == cache.resource then Music.stop() end end)
