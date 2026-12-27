-- ox_inventory: copy the items you do not have yet into ox_inventory/data/items.lua
-- lockpick opens doors during a burglary (config/security.lua), the others come out of the kitchen (config/life.lua)
-- copy only the lines between the brackets
return {
    ['lockpick'] = { label = 'Lockpick', weight = 160 },
    ['coffee'] = { label = 'Coffee', weight = 250, client = { status = { thirst = 150000 }, anim = 'drinking', prop = { model = 'p_amb_coffeecup_01', pos = vec3(0.01, 0.01, 0.06), rot = vec3(5.0, 5.0, -180.5) }, usetime = 2500 } },
    ['sandwich'] = { label = 'Sandwich', weight = 200, client = { status = { hunger = 200000 }, anim = 'eating', prop = { model = 'prop_sandwich_01', pos = vec3(0.02, 0.02, -0.02), rot = vec3(0.0, 0.0, 0.0) }, usetime = 2500 } },
    ['burger'] = { label = 'Burger', weight = 220, client = { status = { hunger = 200000 }, anim = 'eating', prop = 'burger', usetime = 2500 } },
    ['grape'] = { label = 'Grapes', weight = 100 },
    ['grapejuice'] = { label = 'Grape Juice', weight = 300, client = { status = { thirst = 200000 }, anim = 'drinking', prop = { model = 'prop_ld_flow_bottle', pos = vec3(0.03, 0.03, 0.02), rot = vec3(0.0, 0.0, -1.5) }, usetime = 2500 } },
}
