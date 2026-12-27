-- ESX with qs-inventory: adds the items that are missing. With ox_inventory use ox_inventory.lua instead.
INSERT IGNORE INTO items (name, label, weight) VALUES
    ('lockpick', 'Lockpick', 1), ('coffee', 'Coffee', 1), ('sandwich', 'Sandwich', 1),
    ('burger', 'Burger', 1), ('grape', 'Grapes', 1), ('grapejuice', 'Grape Juice', 1);
