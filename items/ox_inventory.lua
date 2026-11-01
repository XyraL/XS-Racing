-- Paste this into ox_inventory/data/items.lua, replacing any entry with the same name.
-- Image: copy inventory_images/racing_laptop.png into ox_inventory/web/images.

['racing_laptop'] = {
    label = 'Racing Tablet',
    weight = 1500,
    stack = false,
    description = 'A tablet with the XS-Racing board on it.',
    client = { export = 'XS-Racing.useLaptop' },
},
