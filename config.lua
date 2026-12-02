Config = {}

-- vanta-target interactions (on by default; `setr UseTarget false` in server.cfg for [E] prompts)
Config.UseTarget = GetConvar('UseTarget', 'true') ~= 'false' and GetResourceState('vanta-target') ~= 'missing'

Config.Jobname = 'trucker'
Config.RequireDuty = true             -- the job must be on duty (trucker is on duty by default in vanta-core)

-- ── Trucks ─────────────────────────────────────────────────────────────────
Config.TruckerJobTruckDeposit = 125   -- taken (cash first, then bank) when a truck comes out, refunded when it's returned
Config.PlatePrefix = 'TRUK'
Config.ReturnDistance = 25.0          -- the truck must be this close to the truck storage to be returned

-- rep: trucker reputation needed (one point per delivered store). cargodoors: the doors to open for boxes.
-- trunkpos: how far from the truck's centre the back is (metres).
Config.TruckerJobVehicles = {
    ['rumpo'] = { label = 'Rumpo Delivery Van', rep = 0, cargodoors = { 2, 3 }, trunkpos = 2.5 },
    ['benson'] = { label = 'Benson Box Truck', rep = 0, cargodoors = { 5 }, trunkpos = 4.5 },
    ['mule5'] = { label = 'Mule Box Truck', rep = 0, cargodoors = { 2, 3 }, trunkpos = 4.0 },
    ['pounder'] = { label = 'Pounder Box Truck', rep = 0, cargodoors = { 2, 3 }, trunkpos = 7.0 },
    ['boxville4'] = { label = 'Boxville StepVan', rep = 0, cargodoors = { 2, 3 }, trunkpos = 3.0 },
}

-- ── Deliveries (all decided by the server) ─────────────────────────────────
Config.TruckerJobMaxDrops = 20        -- stores before you must return to the station to reload
Config.TruckerJobFixedLocation = false -- true: always the closest store not yet done, instead of a random one
Config.BoxesPerStore = { 1, 3 }
Config.BoxTime = 2000                 -- ms to take a box out of the truck (checked by the server)
Config.DeliverDistance = 5.0          -- how close to the store's door you must be to hand a box over
Config.TruckAtStoreDistance = 50.0    -- the truck must be parked this close to the store
Config.TrunkMargin = 3.0              -- how far from the back of the truck you can be to take a box

-- Pay per store = Base + PerKm × the distance from the last stop (the depot or the last store), worked out
-- on the server from these coordinates. Bonus for 5+ stores and the tax are percentages of the payslip.
Config.Pay = { Base = 150, PerKm = 120, BonusPercent = 20, BonusFrom = 5, TaxPercent = 15 }

-- ── Anti-cheat limits ──────────────────────────────────────────────────────
Config.MinSecondsPerStore = 20        -- driving to a store can't take less than this...
Config.MaxAverageSpeed = 45.0         -- ...or than the distance at this speed (m/s, about 160 km/h)
Config.MaxStoresPerHour = 30          -- stores one character can be paid for per hour

-- ── Cryptostick finds ──────────────────────────────────────────────────────
Config.GiveCryptoStick = true
Config.CryptoStickChance = 26         -- percent chance per finished store (rolled on the server)

-- Restock the store's shelves when it's delivered to (server event of a shops resource, if one is running)
Config.RestockEvent = 'qb-shops:server:RestockShopItems'
Config.ShopsResources = { 'vanta-shops', 'qb-shops' }

-- ── Places ─────────────────────────────────────────────────────────────────
Config.TruckerJobLocations = {
    ['main'] = {
        label = 'Truck Shed',
        coords = vector4(153.68, -3211.88, 5.91, 274.5),
    },
    ['vehicle'] = {
        label = 'Truck Storage',
        coords = vector4(141.12, -3204.31, 5.85, 267.5),
    },
    -- the stores (name = the shop's name in the shops resource, for the restock)
    ['stores'] = {
        { name = '247supermarket', label = '24/7 Strawberry', coords = vector3(24.47, -1346.62, 29.5) },
        { name = '247supermarket2', label = '24/7 Chumash', coords = vector3(-3039.54, 584.38, 7.91) },
        { name = '247supermarket3', label = '24/7 Banham Canyon', coords = vector3(-3242.97, 1000.01, 12.83) },
        { name = '247supermarket4', label = '24/7 Paleto Bay', coords = vector3(1728.07, 6415.63, 35.04) },
        { name = '247supermarket5', label = '24/7 Sandy Shores', coords = vector3(1959.82, 3740.48, 32.34) },
        { name = '247supermarket6', label = '24/7 Harmony', coords = vector3(549.13, 2670.85, 42.16) },
        { name = '247supermarket7', label = '24/7 Grand Senora', coords = vector3(2677.47, 3279.76, 55.24) },
        { name = '247supermarket8', label = '24/7 Tataviam', coords = vector3(2556.66, 380.84, 108.62) },
        { name = '247supermarket9', label = '24/7 Downtown Vinewood', coords = vector3(372.66, 326.98, 103.57) },
        { name = 'ltdgasoline', label = 'LTD Davis', coords = vector3(-47.02, -1758.23, 29.42) },
        { name = 'ltdgasoline2', label = 'LTD Little Seoul', coords = vector3(-706.06, -913.97, 19.22) },
        { name = 'ltdgasoline3', label = 'LTD Richman Glen', coords = vector3(-1820.02, 794.03, 138.09) },
        { name = 'ltdgasoline4', label = 'LTD Mirror Park', coords = vector3(1164.71, -322.94, 69.21) },
        { name = 'ltdgasoline5', label = 'LTD Grapeseed', coords = vector3(1697.87, 4922.96, 42.06) },
        { name = 'robsliquor', label = 'Rob\'s Liquor Vespucci Canals', coords = vector3(-1221.58, -908.15, 12.33) },
        { name = 'robsliquor2', label = 'Rob\'s Liquor Morningwood', coords = vector3(-1486.59, -377.68, 40.16) },
        { name = 'robsliquor3', label = 'Rob\'s Liquor Chumash', coords = vector3(-2966.39, 391.42, 15.04) },
        { name = 'robsliquor4', label = 'Rob\'s Liquor Route 68', coords = vector3(1165.17, 2710.88, 38.16) },
        { name = 'robsliquor5', label = 'Rob\'s Liquor El Rancho', coords = vector3(1134.2, -982.91, 46.42) },
    },
}
Config.GarageDistance = 10.0          -- how close to the truck storage you must be to take a truck
Config.PayslipDistance = 5.0          -- how close to the truck shed you must be for the payslip
