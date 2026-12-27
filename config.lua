-- START HERE. This is the only file you have to look at to run the script.
-- Everything set to 'auto' is found on its own. Prices and rules are in the config folder, one file for each subject.
return {
    -- Language: a file name of the locales folder without .json. Ready: en, tr, de, es, fr, pt
    language = 'tr',

    -- What your server uses. 'auto' picks the first one that runs
    framework = 'auto',         -- 'auto', 'qbx' (qbx_core), 'qb' (qb-core) or 'esx' (es_extended)
    inventory = 'auto',         -- 'auto', 'ox_inventory', 'qb-inventory', 'ps-inventory' or 'qs-inventory'
    target = 'auto',            -- 'auto', 'ox_target', 'qb-target' or 'key' (press E, no target script needed)
    garage = 'auto',            -- 'auto', 'qbx_garages', 'builtin' (works on every framework) or false for no garages

    -- Music by link. Residents paste a link in the home menu, everyone in the home hears it from the speaker
    music = {
        script = 'auto',        -- 'auto', 'xsound' (free), 'mx-surround', 'evo_sound', 'msk_sounds', 'high_3dsounds', 'custom' (bridge/music.lua) or 'builtin'.
                                -- 'builtin' needs no other script but only plays direct links to a file or a radio stream (.mp3, .ogg), not YouTube
        links = true,           -- false: only the four songs of the script
        range = 18.0,           -- meters
        volume = 50,            -- volume of a new song, 1-100
        -- Only links to these sites are played, so nobody can point the players at a page of their own. Add your radio station here
        sites = { 'youtube.com', 'youtu.be', 'soundcloud.com' },
    },

    commands = {
        agent = 'realestate',   -- agents: build homes, manage them. Everyone else: list of homes on the market
        home = 'home',          -- residents: furniture, keys, bills. Works inside the home and at its door
        admin = 'homeadmin',    -- admin: every home, who lives there and what happened
        photo = 'homephotos',   -- admin, optional: takes new store pictures of the game's own furniture
        view = 'homeviews',     -- admin, optional: takes pictures from the game for the windows. Without them the blinds are down
        week = 'homeweek',      -- admin: charges the week right now. Works while "set eg_test true" is in server.cfg
    },

    -- Everyone who may use the admin commands: an ace group of server.cfg
    admin = 'group.admin',
}
