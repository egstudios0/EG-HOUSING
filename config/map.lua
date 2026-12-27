-- Places: where homes cannot be built, the storage of the city, the first home, the rooms under the map and the view of the windows.
return {
    -- ===== Storage =====
    -- Things of a lost home wait here
    escrow = { at = vec4(278.42, -1118.06, 29.42, 180.0), days = 30, slots = 100, weight = 500000 },

    -- ===== New characters =====
    -- Everyone gets a room in the same building. false: they start at the default place of the framework
    starter = {
        at = vec4(291.52, -1078.67, 29.40, 270.79),
        interior = 2,
        label = 'Fantastic Plaza',
        rent = 1980,
        free = 7,               -- days without rent
    },

    -- ===== Inside =====
    depth = 100.0,              -- meters under the door. Less than 90 lets parts of the map show up in the walls
    bucket = 5000,              -- routing buckets start here: 5000 + home id
    light = { hour = 22, minute = 0, level = 60, power = 1.0, fill = 1.0 }, -- clock inside. level: brightness of a new home, residents change it in the menu. power and fill: strength of all ceiling lights and of the soft light around them
    fight = 60,                 -- seconds after a fight before someone can enter a home

    -- ===== Building =====
    corners = { min = 3, max = 16 },
    size = { min = 40, max = 4000 }, -- m2 of the lot
    garages = 3,
    blips = { market = true, own = true },
    -- Homes cannot be built here
    blocked = {
        { at = vec3(440.8, -982.0, 30.7), radius = 60.0 },      -- Mission Row police
        { at = vec3(299.3, -584.7, 43.3), radius = 70.0 },      -- Pillbox hospital
        { at = vec3(1853.2, 3686.6, 34.3), radius = 40.0 },     -- Sandy Shores sheriff
        { at = vec3(-448.4, 6012.6, 31.7), radius = 45.0 },     -- Paleto sheriff
        { at = vec3(1839.6, 3672.9, 34.3), radius = 30.0 },     -- Sandy Shores medical
        { at = vec3(-1629.9, -850.7, 9.1), radius = 40.0 },     -- Palm Paws
        { at = vec3(215.8, -810.1, 30.7), radius = 60.0 },      -- Legion Square garage
        { at = vec3(235.0, 216.4, 106.3), radius = 40.0 },      -- Pacific Standard bank
        { at = vec3(1690.0, 2600.0, 45.5), radius = 220.0 },    -- Prison
        { at = vec3(-2200.0, 3100.0, 32.8), radius = 500.0 },   -- Fort Zancudo
    },

    -- ===== Windows =====
    -- What is seen through the windows, by the game's zone names. from and to: where the picture is taken (see commands.view)
    views = {
        city = { from = vec3(-640.0, -260.0, 78.0), to = vec3(-75.0, -820.0, 120.0) },
        hills = { from = vec3(-438.0, 1052.0, 344.0), to = vec3(-75.0, -820.0, 90.0), zones = { 'CHIL', 'RGLEN', 'VINE', 'WVINE', 'RICHM', 'BHAMCA', 'CHU', 'PALHIGH' } },
        beach = { from = vec3(-1210.0, -1290.0, 30.0), to = vec3(-1720.0, -1120.0, 14.0), zones = { 'VESP', 'VCANA', 'BEACH', 'DELPE', 'DELBE', 'MORN', 'PBLUFF' } },
        south = { from = vec3(120.0, -1890.0, 44.0), to = vec3(-75.0, -820.0, 110.0), zones = { 'DAVIS', 'STRAW', 'CHAMH', 'RANCHO', 'LMESA', 'MURRI', 'EBURO', 'CYPRE', 'BANNING' } },
        desert = { from = vec3(1905.0, 3705.0, 50.0), to = vec3(900.0, 4900.0, 170.0), zones = { 'SANDY', 'DESRT', 'GRAPES', 'HARMO', 'PALETO', 'PROCOB', 'SLAB' } },
    },
}
