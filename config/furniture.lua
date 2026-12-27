-- Furniture, storage sizes, room sets, deliveries, the garden and dirt. Prices of single pieces: data/catalog.lua and data/game_props.lua.
return {
    -- ===== Furniture =====
    class = {
        economy = { items = 80, slots = 30, weight = 40000 },
        standard = { items = 150, slots = 50, weight = 80000 },
        luxury = { items = 300, slots = 80, weight = 150000 },
    },
    refund = { minutes = 10, late = 0.5 }, -- full price back in the first minutes, then this part
    props = true,               -- the 131 pieces of data/props.lua: studio, gaming room, bar, street culture, wall decor
    gameProps = true,           -- furniture that is already in the game. false: only our own

    sets = 0.10,                -- a room set costs this much less than its pieces
    layouts = 3,                -- arrangements of the furniture a home can keep

    -- ===== Garden =====
    -- items: pieces on the lot, they also count towards the limit of the home. show: meters from which people see them
    yard = { items = 40, show = 90.0 },

    -- ===== Deliveries =====
    -- Ordered furniture comes to the door for free. Placing it at once costs a part of the price on top, never more than most
    delivery = { minutes = 120, part = 0.10, most = 150 },

    -- ===== Dirt =====
    -- speed and rubbish: points out of 100 for every hour someone spends in the home. bag: points at which the rubbish has to go out
    dirt = { speed = 10, rubbish = 15, bag = 60, pieces = 10, time = 4500 },
}
