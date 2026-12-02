-- vanta-truckerjob server. It owns every delivery run: it checks the job and duty, takes and refunds the
-- truck deposit, spawns the truck and gives its keys, chooses each store, times every box, checks where the
-- player and the truck are, and pays by the distance it works out itself from config. Clients only ask
-- ("a truck", "take a box", "deliver it", "my payslip", "return the truck").

Core = exports['vanta-core']:GetCoreObject()
AddEventHandler('Vanta:Server:UpdateObject', function() Core = exports['vanta-core']:GetCoreObject() end)

local runs = {}       -- [src] = run (see Trucker.TakeTruck)
local paidAt = {}     -- [citizenid] = { ms, ... } stores paid, for Config.MaxStoresPerHour
local lastAsk = {}    -- [src] = { [kind] = ms }

local Trucker = {}
TruckerJob = Trucker -- for the tests

local HOUR = 3600 * 1000

local function now() return GetGameTimer() end

local function notify(src, key, kind, subs)
    Core.Functions.Notify(src, Lang:t(key, subs), kind or 'primary')
end

local function coordsOf(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped)
end

local function dist(a, b)
    if not a or not b then return math.huge end
    return #(vector3(a.x, a.y, a.z) - vector3(b.x, b.y, b.z))
end

local function rateLimit(src, kind, ms)
    local t = lastAsk[src] or {}
    lastAsk[src] = t
    if t[kind] and now() - t[kind] < ms then return false end
    t[kind] = now()
    return true
end

local function worker(src)
    local Player = Core.Functions.GetPlayer(src)
    local job = Player and Player.PlayerData.job
    if not job or job.name ~= Config.Jobname then return nil end
    if Config.RequireDuty and not job.onduty then return nil end
    return Player
end

local function rep(Player)
    if Player.Functions.GetRep then return Player.Functions.GetRep(Config.Jobname) or 0 end
    local r = Player.PlayerData.metadata and Player.PlayerData.metadata.rep
    return r and r[Config.Jobname] or 0
end

local function inventory()
    local name = Core.Config.Integrations and Core.Config.Integrations.Inventory or 'vanta-inventory'
    if GetResourceState(name) ~= 'started' then return nil end
    return exports[name], name
end

local function keys(fn, src, plate)
    for _, res in ipairs({ 'vanta-vehiclekeys', 'qb-vehiclekeys' }) do
        if GetResourceState(res) == 'started' then
            pcall(function() exports[res][fn](exports[res], src, plate) end)
            return
        end
    end
end

local function stores() return Config.TruckerJobLocations['stores'] end
local function depot() return Config.TruckerJobLocations['vehicle'].coords end

-- ── Trucks ─────────────────────────────────────────────────────────────────

local function truckOf(run)
    local t = run and run.truck
    if t and DoesEntityExist(t.veh) then return t.veh, t end
    return nil
end

local function spotFree(spot)
    for _, veh in ipairs(GetAllVehicles()) do
        if dist(GetEntityCoords(veh), spot) < 3.0 then return false end
    end
    return true
end

local function removeTruck(src, run)
    local t = run and run.truck
    if not t then return end
    if DoesEntityExist(t.veh) then DeleteEntity(t.veh) end
    if src then keys('RemoveKeys', src, t.plate) end
    run.truck = nil
end

-- ── Stores ─────────────────────────────────────────────────────────────────

--- Pay for driving from `from` to a store: base + per km, from config coordinates only.
function Trucker.PayFor(from, storeIndex)
    local km = dist(from, stores()[storeIndex].coords) / 1000
    return math.floor(Config.Pay.Base + Config.Pay.PerKm * km)
end

local function nextStore(run)
    local list = {}
    for i = 1, #stores() do
        if not run.done[i] then list[#list + 1] = i end
    end
    if #list == 0 then -- every store done: start over
        run.done = {}
        for i = 1, #stores() do list[i] = i end
    end
    local pick
    if Config.TruckerJobFixedLocation then
        local best = math.huge
        for _, i in ipairs(list) do
            local d = dist(run.from, stores()[i].coords)
            if d < best then pick, best = i, d end
        end
    else
        pick = list[math.random(1, #list)]
    end
    local boxes = math.random(Config.BoxesPerStore[1], Config.BoxesPerStore[2])
    -- the drive can't be faster than the distance at MaxAverageSpeed
    local minTime = math.max(Config.MinSecondsPerStore, dist(run.from, stores()[pick].coords) / Config.MaxAverageSpeed) * 1000
    run.store = { index = pick, boxes = boxes, left = boxes, since = now(), minTime = minTime, pay = Trucker.PayFor(run.from, pick) }
    run.holding = nil
end

local function storeInfo(run)
    local s = run.store
    if not s then return { returning = true, drops = run.drops, earned = run.earned } end
    return { store = s.index, boxes = s.left, drops = run.drops, earned = run.earned }
end

local function paidThisHour(cid)
    local fresh = {}
    for _, at in ipairs(paidAt[cid] or {}) do
        if now() - at < HOUR then fresh[#fresh + 1] = at end
    end
    paidAt[cid] = fresh
    return #fresh
end

-- ── Requests ───────────────────────────────────────────────────────────────

--- The trucks this player may take, for the menu: { { model, label, rep, locked } }.
function Trucker.Trucks(src)
    local Player = worker(src)
    if not Player then return nil end
    local mine = rep(Player)
    local list = {}
    for model, v in pairs(Config.TruckerJobVehicles) do
        list[#list + 1] = { model = model, label = v.label, rep = v.rep or 0, locked = mine < (v.rep or 0) }
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    return list
end

--- Takes a truck out at the truck storage and starts deliveries. Returns { netId, plate, model, store, boxes }.
function Trucker.TakeTruck(src, model)
    local Player = worker(src)
    if not Player then return notify(src, 'error.job', 'error') end
    if type(model) ~= 'string' or not rateLimit(src, 'truck', 3000) then return nil end
    local spec = Config.TruckerJobVehicles[model]
    if not spec then return nil end
    if dist(coordsOf(src), depot()) > Config.GarageDistance then return nil end
    local run = runs[src]
    if run and truckOf(run) then return notify(src, 'error.have_truck', 'error') end
    if rep(Player) < (spec.rep or 0) then return notify(src, 'error.no_rep', 'error') end
    if not spotFree(depot()) then return notify(src, 'error.spot_taken', 'error') end

    local deposit = Config.TruckerJobTruckDeposit
    local account = 'cash'
    if not Player.Functions.RemoveMoney('cash', deposit, 'trucker-deposit') then
        account = 'bank'
        if not Player.Functions.RemoveMoney('bank', deposit, 'trucker-deposit') then
            return notify(src, 'error.no_deposit', 'error', { value = deposit })
        end
    end
    local veh = Core.Functions.SpawnVehicle(src, model, depot(), true)
    if not veh or veh == 0 or not DoesEntityExist(veh) then
        Player.Functions.AddMoney(account, deposit, 'trucker-deposit-refund')
        return notify(src, 'error.no_truck', 'error')
    end
    local plate = Config.PlatePrefix .. tostring(math.random(1000, 9999))
    SetVehicleNumberPlateText(veh, plate)
    keys('GiveKeys', src, plate) -- keys come from the server, right after the spawn
    notify(src, account == 'cash' and 'success.paid_with_cash' or 'success.paid_with_bank', 'success', { value = deposit })

    run = run or { cid = Player.PlayerData.citizenid, earned = 0, drops = 0, done = {} }
    run.truck = { veh = veh, plate = plate, model = model, deposit = deposit, netId = NetworkGetNetworkIdFromEntity(veh) }
    run.from = depot()
    run.sinceReload = 0
    runs[src] = run
    nextStore(run)

    local info = storeInfo(run)
    info.netId, info.plate, info.model = run.truck.netId, plate, model
    return info
end

--- Takes a box out of the back of the truck at the store. Returns how long it takes (ms), or nil.
function Trucker.TakeBox(src)
    local run = runs[src]
    local s = run and run.store
    if not s or run.holding or not worker(src) then return nil end
    local ped = GetPlayerPed(src)
    if GetVehiclePedIsIn(ped, false) ~= 0 then return notify(src, 'error.get_out_vehicle', 'error') end
    local veh, t = truckOf(run)
    if not veh then return notify(src, 'error.no_truck', 'error') end
    local store = stores()[s.index].coords
    if dist(GetEntityCoords(veh), store) > Config.TruckAtStoreDistance then return notify(src, 'error.truck_far', 'error') end
    if dist(coordsOf(src), GetEntityCoords(veh)) > Config.TruckerJobVehicles[t.model].trunkpos + Config.TrunkMargin then
        return notify(src, 'error.too_far_from_trunk', 'error')
    end
    if s.left == s.boxes and now() - s.since < s.minTime then return notify(src, 'error.too_fast', 'error') end
    run.holding = { at = now(), duration = Config.BoxTime }
    return Config.BoxTime
end

--- Hands the box over at the store's door. Returns the new state, nil to try again (too far away), or
--- false when there was no box to deliver.
function Trucker.Deliver(src)
    local run = runs[src]
    local s = run and run.store
    local holding = run and run.holding
    if not s or not holding or not worker(src) then return false end
    if now() - holding.at < holding.duration - 300 then -- the client skipped taking the box out
        run.holding = nil
        return false
    end
    local store = stores()[s.index]
    if dist(coordsOf(src), store.coords) > Config.DeliverDistance then return notify(src, 'error.too_far_from_delivery', 'error') end
    run.holding = nil
    s.left = s.left - 1
    if s.left > 0 then return { left = s.left } end

    -- the store is done
    run.done[s.index] = true
    run.from = store.coords
    run.sinceReload = run.sinceReload + 1
    local cid = run.cid
    if paidThisHour(cid) < Config.MaxStoresPerHour then
        run.earned = run.earned + s.pay
        run.drops = run.drops + 1
        table.insert(paidAt[cid], now())
    else
        notify(src, 'error.store_limit', 'error')
    end
    for _, res in ipairs(Config.ShopsResources) do
        if GetResourceState(res) == 'started' then TriggerEvent(Config.RestockEvent, store.name) break end
    end
    if Config.GiveCryptoStick and math.random(1, 100) <= Config.CryptoStickChance then
        local inv, name = inventory()
        if inv and inv:AddItem(src, 'cryptostick', 1, false, false, 'vanta-truckerjob:store') then
            TriggerClientEvent(name .. ':client:ItemBox', src, Core.Shared.Items['cryptostick'], 'add')
        end
    end
    if run.sinceReload >= Config.TruckerJobMaxDrops then
        run.store = nil -- back to the station to reload
    else
        nextStore(run)
    end
    local info = storeInfo(run)
    info.left = 0
    info.finished = true
    return info
end

--- Pays what's been earned, at the truck shed. Returns the amount paid, or nil.
function Trucker.Payslip(src)
    local run = runs[src]
    local Player = Core.Functions.GetPlayer(src)
    if not Player or not rateLimit(src, 'pay', 2000) then return nil end
    if dist(coordsOf(src), Config.TruckerJobLocations['main'].coords) > Config.PayslipDistance then return nil end
    if not run or run.drops < 1 then return notify(src, 'error.no_work_done', 'error') end
    local pay = run.earned
    if run.drops >= Config.Pay.BonusFrom then pay = pay + pay * Config.Pay.BonusPercent / 100 end
    pay = math.floor(pay - pay * Config.Pay.TaxPercent / 100)
    Player.Functions.AddMoney('bank', pay, 'trucker-salary')
    if Player.Functions.AddRep then Player.Functions.AddRep(Config.Jobname, run.drops) end
    notify(src, 'success.you_earned', 'success', { value = pay })
    run.earned, run.drops = 0, 0
    if truckOf(run) and not run.store then -- reloaded at the station: next round of stores
        run.from = Config.TruckerJobLocations['main'].coords
        run.sinceReload = 0
        nextStore(run)
    elseif not truckOf(run) then
        runs[src] = nil
    end
    return { paid = pay, route = runs[src] and storeInfo(runs[src]) or nil }
end

--- Returns the truck at the truck storage: the deposit comes back. Returns true.
function Trucker.ReturnTruck(src)
    local run = runs[src]
    local veh, t = truckOf(run)
    if not veh then return nil end
    if dist(GetEntityCoords(veh), depot()) > Config.ReturnDistance then return notify(src, 'error.not_at_storage', 'error') end
    if GetVehiclePedIsIn(GetPlayerPed(src), false) ~= veh then return notify(src, 'error.no_driver', 'error') end
    local Player = Core.Functions.GetPlayer(src)
    removeTruck(src, run)
    run.store, run.holding = nil, nil
    if Player then
        Player.Functions.AddMoney('cash', t.deposit, 'trucker-deposit-refund')
        notify(src, 'success.refund_to_cash', 'success', { value = t.deposit })
    end
    if run.drops < 1 then runs[src] = nil end
    return true
end

function Trucker.Run(src) return runs[src] end

Core.Functions.CreateCallback('vanta-truckerjob:server:Trucks', function(source, cb) cb(Trucker.Trucks(source)) end)
Core.Functions.CreateCallback('vanta-truckerjob:server:TakeTruck', function(source, cb, model) cb(Trucker.TakeTruck(source, model)) end)
Core.Functions.CreateCallback('vanta-truckerjob:server:TakeBox', function(source, cb) cb(Trucker.TakeBox(source)) end)
Core.Functions.CreateCallback('vanta-truckerjob:server:Deliver', function(source, cb) cb(Trucker.Deliver(source)) end)
Core.Functions.CreateCallback('vanta-truckerjob:server:Payslip', function(source, cb) cb(Trucker.Payslip(source)) end)
Core.Functions.CreateCallback('vanta-truckerjob:server:ReturnTruck', function(source, cb) cb(Trucker.ReturnTruck(source)) end)

RegisterNetEvent('vanta-truckerjob:server:DropBox', function()
    local run = runs[source]
    if run then run.holding = nil end
end)

-- ── Cleanup ────────────────────────────────────────────────────────────────

AddEventHandler('playerDropped', function()
    local src = source
    removeTruck(nil, runs[src]) -- the deposit and unpaid deliveries are lost
    runs[src], lastAsk[src] = nil, nil
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, run in pairs(runs) do removeTruck(nil, run) end
end)
