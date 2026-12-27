-- qb-inventory, ps-inventory, qs-inventory: copy the items you do not have yet into qb-core/shared/items.lua
-- copy only the lines between the brackets
return {
    lockpick   = { name = 'lockpick', label = 'Lockpick', weight = 300, type = 'item', image = 'lockpick.png', unique = false, useable = true, shouldClose = true, description = 'Opens doors that are not yours' },
    coffee     = { name = 'coffee', label = 'Coffee', weight = 200, type = 'item', image = 'coffee.png', unique = false, useable = true, shouldClose = true, description = 'Fresh from the kitchen' },
    sandwich   = { name = 'sandwich', label = 'Sandwich', weight = 200, type = 'item', image = 'sandwich.png', unique = false, useable = true, shouldClose = true, description = 'Made at home' },
    burger     = { name = 'burger', label = 'Burger', weight = 220, type = 'item', image = 'burger.png', unique = false, useable = true, shouldClose = true, description = 'Made at home' },
    grape      = { name = 'grape', label = 'Grape', weight = 100, type = 'item', image = 'grape.png', unique = false, useable = false, shouldClose = false, description = 'Good for juice' },
    grapejuice = { name = 'grapejuice', label = 'Grape Juice', weight = 200, type = 'item', image = 'grapejuice.png', unique = false, useable = true, shouldClose = true, description = 'Fresh from the kitchen' },
}
