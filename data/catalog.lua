-- Everything that can be bought for a home.
-- group: tab of the store. use: what it does. size: width, depth, height in meters (read from the game when missing)
-- wall: hangs on a wall. seats: x, y, z, turn. watt: dollars added to the weekly power bill
local sofa = { group = 'seating', size = vec3(2.2, 0.95, 0.86), use = 'sit', seats = { { -0.62, -0.12, 0.46, 180.0 }, { 0.0, -0.12, 0.46, 180.0 }, { 0.62, -0.12, 0.46, 180.0 } }, price = 1450 }
local armchair = { group = 'seating', size = vec3(0.8, 0.76, 0.9), use = 'sit', seats = { { 0.0, -0.06, 0.47, 180.0 } }, price = 520 }
local chair = { group = 'seating', size = vec3(0.46, 0.52, 0.88), use = 'sit', seats = { { 0.0, -0.04, 0.49, 180.0 } }, price = 90 }
local bed = { group = 'bed', size = vec3(1.92, 2.25, 1.15), use = 'sleep', seats = { { -0.45, -0.05, 0.62, 180.0 }, { 0.45, -0.05, 0.62, 180.0 } }, price = 1200 }
local rug = { group = 'rug', size = vec3(2.45, 1.6, 0.02), flat = true, price = 240 }
local painting = { group = 'decor', size = vec3(0.85, 0.04, 0.85), wall = true, price = 160 }

local own = {
    { 'le_sofa_teal', 'sofa', sofa, '#1f5a5c' }, { 'le_sofa_grey', 'sofa', sofa, '#74787c' }, { 'le_sofa_cognac', 'sofa', sofa, '#8a4c28' }, { 'le_sofa_oat', 'sofa', sofa, '#cec0a8' }, { 'le_sofa_rust', 'sofa', sofa, '#a64e2e' },
    { 'le_armchair_mustard', 'armchair', armchair, '#c88c30' }, { 'le_armchair_teal', 'armchair', armchair, '#1f5a5c' }, { 'le_armchair_grey', 'armchair', armchair, '#74787c' }, { 'le_armchair_navy', 'armchair', armchair, '#283652' },
    { 'le_chair_cognac', 'chair', chair, '#8a4c28' }, { 'le_chair_navy', 'chair', chair, '#283652' },
    { 'le_bed_rust', 'bed', bed, '#b25c3c' }, { 'le_bed_navy', 'bed', bed, '#283652' }, { 'le_bed_oat', 'bed', bed, '#cec0a8' },
    { 'le_nightstand', 'nightstand', { group = 'bed', size = vec3(0.46, 0.38, 0.52), use = 'storage', price = 130 } },
    { 'le_fireplace', 'fireplace', { group = 'decor', size = vec3(1.62, 0.62, 1.16), use = 'fire', price = 1900, glow = { 0.0, -0.45, 0.4, 4.5 } } },
    { 'le_petbed', 'petbed', { group = 'decor', size = vec3(0.94, 0.94, 0.19), use = 'pet', price = 140 } },
    { 'le_petbowl', 'petbowl', { group = 'decor', size = vec3(0.5, 0.24, 0.15), price = 45 } },
    { 'le_wardrobe', 'wardrobe', { group = 'storage', size = vec3(1.6, 0.6, 2.15), use = 'wardrobe', price = 760 } },
    { 'le_bookshelf', 'bookshelf', { group = 'storage', size = vec3(1.0, 0.3, 1.95), use = 'storage', price = 340 } },
    { 'le_tvunit', 'tvunit', { group = 'storage', size = vec3(1.8, 0.44, 0.54), use = 'storage', price = 390 } },
    { 'le_safe', 'safe', { group = 'storage', size = vec3(0.5, 0.52, 0.61), use = 'safe', price = 2400 } },
    { 'le_coffee', 'coffee', { group = 'table', size = vec3(0.9, 0.9, 0.4), price = 180 } },
    { 'le_dining', 'dining', { group = 'table', size = vec3(1.7, 0.9, 0.76), price = 480 } },
    { 'le_desk', 'desk', { group = 'table', size = vec3(1.5, 0.7, 0.76), price = 1350, watt = 30 } },
    { 'le_counter', 'counter', { group = 'kitchen', size = vec3(1.8, 0.64, 2.15), use = 'cook', price = 1900, watt = 15 } },
    { 'le_counter_low', 'counter_low', { group = 'kitchen', size = vec3(1.8, 0.64, 0.92), use = 'cook', price = 1400, watt = 15 } },
    { 'le_counter_long', 'counter_long', { group = 'kitchen', size = vec3(3.0, 0.64, 2.15), use = 'cook', price = 2900, watt = 15 } },
    { 'le_fridge', 'fridge', { group = 'kitchen', size = vec3(0.77, 0.76, 1.87), use = 'storage', price = 1150, watt = 20 } },
    { 'le_vanity', 'vanity', { group = 'bath', size = vec3(0.94, 0.5, 1.1), use = 'wash', price = 620 } },
    { 'le_bathtub', 'bathtub', { group = 'bath', size = vec3(1.95, 0.82, 0.95), price = 1300 } },
    { 'le_toilet', 'toilet', { group = 'bath', size = vec3(0.42, 0.7, 0.8), use = 'sit', seats = { { 0.0, -0.08, 0.45, 180.0 } }, price = 260 } },
    { 'le_washer', 'washer', { group = 'bath', size = vec3(0.6, 0.64, 0.85), price = 640, watt = 25, water = true } },
    { 'le_tv', 'tv', { group = 'electronics', size = vec3(1.35, 0.26, 0.86), use = 'tv', price = 980, watt = 15 } },
    { 'le_floorlamp', 'floorlamp', { group = 'light', size = vec3(0.75, 0.36, 1.7), use = 'lamp', glow = { 0.42, 0.0, 1.5, 5.5 }, price = 210, watt = 5 } },
    { 'le_tablelamp', 'tablelamp', { group = 'light', size = vec3(0.3, 0.3, 0.44), use = 'lamp', glow = { 0.0, 0.0, 0.34, 4.0 }, price = 85, watt = 5 } },
    { 'le_plant', 'plant', { group = 'plant', size = vec3(0.9, 0.9, 1.25), price = 95 } }, { 'le_plant_white', 'plant_white', { group = 'plant', size = vec3(0.8, 0.8, 1.05), price = 110 } },
    { 'le_rug_kilim', 'rug_kilim', rug }, { 'le_rug_diamond', 'rug_diamond', rug }, { 'le_rug_sun', 'rug_sun', rug },
    { 'le_painting_hills', 'painting_hills', painting }, { 'le_painting_circles', 'painting_circles', painting },
    { 'le_mirror', 'mirror', { group = 'decor', size = vec3(0.86, 0.04, 0.86), wall = true, price = 190 } },
}

-- Room sets: bought and placed in one go. The first piece is the one that is held, the others stand around it: model, x, y, turn, height
local sets = {
    { name = 'living', { 'le_sofa_teal' }, { 'le_rug_diamond', 0, -1.35, 0 }, { 'le_coffee', 0, -1.4, 0, 0.02 }, { 'le_armchair_mustard', -1.75, -1.4, 90 }, { 'le_plant', -1.65, 0.05, 0 }, { 'le_floorlamp', 1.45, 0.1, 0 }, { 'le_tvunit', 0, -3.0, 180 }, { 'le_tv', 0, -3.0, 180, 0.54 } },
    { name = 'lounge', { 'le_sofa_cognac' }, { 'le_rug_kilim', 0, -1.35, 0 }, { 'le_coffee', 0, -1.4, 0, 0.02 }, { 'le_armchair_navy', -1.75, -1.4, 90 }, { 'le_armchair_navy', 1.75, -1.4, 270 }, { 'le_plant_white', 1.6, 0.05, 0 } },
    { name = 'bedroom', { 'le_bed_navy' }, { 'le_nightstand', -1.25, 0.9, 0 }, { 'le_nightstand', 1.25, 0.9, 0 }, { 'le_tablelamp', -1.25, 0.9, 0, 0.52 }, { 'le_tablelamp', 1.25, 0.9, 0, 0.52 }, { 'le_rug_sun', 0, -1.95, 0 } },
    { name = 'dining', { 'le_dining' }, { 'le_chair_cognac', -0.42, -0.62, 180 }, { 'le_chair_cognac', 0.42, -0.62, 180 }, { 'le_chair_cognac', -0.42, 0.62, 0 }, { 'le_chair_cognac', 0.42, 0.62, 0 } },
    { name = 'office', { 'le_desk' }, { 'le_chair_navy', 0, -0.62, 180 }, { 'le_bookshelf', 1.4, 0.2, 0 }, { 'le_plant_white', -1.25, 0.05, 0 } },
}

local catalog = { items = {}, order = {}, sets = sets }

-- What may stand in a garden: nothing that hangs on a wall and nothing that opens the storage of the home
function catalog.outside(item) return not item.wall and not ({ storage = true, safe = true, wardrobe = true })[item.use] end

-- Price of a piece as part of a set
function catalog.price(model, off) return math.floor(catalog.items[model].price * (1 - off)) end

function catalog.set(name) for _, set in ipairs(sets) do if set.name == name then return set end end end
-- Pieces that can do something of their own
local USES = {
    le_bathtub = 'bathe', apa_mp_h_bathtub_01 = 'bathe', v_res_mbath = 'bathe',
    lh_dartboard = 'dart', prop_dart_bd_cab_01 = 'dart', lh_arcade = 'arcade', prop_arcade_01 = 'arcade',
    lh_boombox = 'music', lh_turntable = 'music', prop_boombox_01 = 'music', prop_hifi_01 = 'music', prop_radio_01 = 'music', prop_mp3_dock = 'music', prop_jukebox_01 = 'music', prop_jukebox_02 = 'music',
    prop_beach_fire = 'fire',
}
local function add(model, item)
    if catalog.items[model] then return end
    item.use = USES[model] or item.use
    item.model = model
    catalog.items[model] = item
    catalog.order[#catalog.order + 1] = model
end

for _, row in ipairs(own) do
    local item = { label = '@item.' .. row[2], image = 'items/' .. row[1] .. '.png', kind = row[2], color = row[4], source = 'own' }
    for key, value in pairs(row[3]) do item[key] = value end
    add(row[1], item)
end
for _, group in ipairs(require 'data.game_props') do
    for i, prop in ipairs(group) do
        add(prop[1], {
            label = prop.type and '@prop.' .. prop.type or '@game.' .. group.kind, look = prop.look and '@look.' .. prop.look, number = not prop.type and i or nil,
            group = group.group, price = prop.price or group.price, use = group.use, flat = group.flat, off = prop.off,
            watt = ({ lamp = 5, tv = 15, fridge = 20 })[group.kind], kind = group.kind, source = 'game',
        })
    end
end

-- The list of data/props.lua: studio, gaming room, bar, street culture and wall decor
local HOLDS = { lh_shelf = true, lh_minifridge = true, lh_milkcrate = true, lh_barcart = true, lh_homebar = true, lh_duffel = true, lh_cooler = true }
local LAMPS = { lh_ledbar = true, lh_ringlight = true, lh_softbox = true, lh_hexlight = true }
local CHAIRS = { lh_chair_red = 0.52, lh_chair_purple = 0.52, lh_chair_white = 0.52, lh_stool = 0.78, lh_lawnchair = 0.42 }
function catalog.join(list)
    for _, prop in ipairs(list) do
        local seat = CHAIRS[prop.model]
        add(prop.model, {
            label = '@' .. prop.model, image = 'props/' .. prop.model .. '.png', group = prop.category, price = prop.price, size = prop.size, wall = prop.wall or nil, source = 'props',
            use = seat and 'sit' or HOLDS[prop.model] and 'storage' or LAMPS[prop.model] and 'lamp' or nil, seats = seat and { { 0.0, -0.05, seat, 180.0 } } or nil,
            glow = LAMPS[prop.model] and { 0.0, -0.1, prop.size.z * 0.85, 4.0 } or nil, watt = LAMPS[prop.model] and 5 or prop.model == 'lh_minifridge' and 15 or prop.model:find('pc') and 20 or nil,
        })
    end
end

return catalog
