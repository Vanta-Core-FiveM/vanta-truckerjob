-- Tests for vanta-truckerjob's server, run with stock Lua 5.4 against fake natives and a fake Vanta Core.
-- Usage (from the repo root): lua tools/test_server.lua
local failures, passes = 0, 0
local realPrint = print
local function check(name, cond, detail)
    if cond then passes = passes + 1 else
        failures = failures + 1
        realPrint('FAIL ' .. name .. (detail ~= nil and (': ' .. tostring(detail)) or ''))
    end
end
print = function() end

local function loadFile(path)
    local f = assert(io.open(path, 'rb'))
    local src = f:read('a'):gsub('`([^`\n]*)`', "joaat('%1')"):gsub('([%w_%.%[%]\'"]+)%s*([%+%-%*/])=%s*', '%1 = %1 %2 ')
    f:close()
    assert(load(src, '@' .. path, 't', _G))()
end

-- ── natives ──
local V = {}
V.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, V) end
V.__add = function(a, b) return setmetatable({ x = a.x + b.x, y = a.y + b.y, z = a.z + b.z }, V) end
V.__len = function(v) return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
function vector4(x, y, z, w) return setmetatable({ x = x, y = y, z = z, w = w }, V) end
function joaat(s) local h = 0 for i = 1, #s do h = (h * 31 + s:lower():byte(i)) % 4294967296 end return h end
local now = 0
function GetGameTimer() return now end
function CreateThread() end
function SetTimeout(_, fn) fn() end
function GetConvar(_, d) return d end
function GetCurrentResourceName() return 'vanta-truckerjob' end
local rolls = {}
math.random = function(a, b)
    if a and b then return table.remove(rolls, 1) or a end -- ranges: the minimum unless told otherwise
    return 0.0
end

local ents, nextEnt = {}, 500
function DoesEntityExist(e) return ents[e] ~= nil end
function GetEntityCoords(e) return ents[e].coords end
function DeleteEntity(e) ents[e] = nil end
function GetAllVehicles() local l = {} for id, e in pairs(ents) do if e.type == 2 then l[#l + 1] = id end end return l end
function SetVehicleNumberPlateText(e, p) ents[e].plate = p end
local seats = {}
function GetVehiclePedIsIn(ped) return seats[ped] or 0 end
function NetworkGetNetworkIdFromEntity(e) return e + 10000 end

local online = {}
function GetPlayerPed(id) id = tonumber(id) return online[id] and (1000 + id) or 0 end

local sent, events, fired = {}, {}, {}
function TriggerEvent(name, ...) fired[#fired + 1] = { name = name, args = { ... } } end
function TriggerClientEvent(name, target, ...) sent[#sent + 1] = { name = name, target = target, args = { ... } } end
local net, handlers = {}, {}
function RegisterNetEvent(name, fn) net[name] = fn end
function AddEventHandler(name, fn) handlers[name] = fn end
local started = { ['vanta-inventory'] = true, ['vanta-vehiclekeys'] = true, ['qb-shops'] = true }
function GetResourceState(name) return started[name] and 'started' or 'missing' end

-- ── fake core, inventory and keys ──
local players, callbacks, commands, notes = {}, {}, {}, {}
local items, keyring = {}, {}
local inventory = {
    AddItem = function(_, src, name, n) items[src][name] = (items[src][name] or 0) + n return true end,
}
local vehiclekeys = {
    GiveKeys = function(_, src, plate) keyring[src] = keyring[src] or {} keyring[src][plate] = true end,
    RemoveKeys = function(_, src, plate) if keyring[src] then keyring[src][plate] = nil end end,
}
local Core = {
    Functions = {}, Commands = {}, Config = { Integrations = { Inventory = 'vanta-inventory' } },
    Shared = { Items = setmetatable({}, { __index = function(_, k) return { name = k } end }) },
}
function Core.Functions.GetPlayer(id) return players[id] end
function Core.Functions.Notify(id, text, kind) notes[#notes + 1] = { id = id, text = text, kind = kind } end
function Core.Functions.CreateCallback(name, fn) callbacks[name] = fn end
local spawnFails = false
function Core.Functions.SpawnVehicle(src, model, coords)
    if spawnFails then return 0 end
    nextEnt = nextEnt + 1
    ents[nextEnt] = { type = 2, model = model, coords = vector3(coords.x, coords.y, coords.z), owner = src }
    return nextEnt
end
function Core.Commands.Add(name, _, _, _, fn, perm) commands[name] = { fn = fn, perm = perm } end
exports = setmetatable({}, {
    __call = function(_, name, fn) _G['export_' .. name] = fn end,
    __index = function(_, name)
        if name == 'vanta-core' then return { GetCoreObject = function() return Core end } end
        if name == 'vanta-inventory' then return inventory end
        if name == 'vanta-vehiclekeys' then return vehiclekeys end
    end,
})

local function join(id, pos, job, bank, cash)
    online[id] = true
    local p = { PlayerData = { source = id, citizenid = 'C' .. id, job = job or { name = 'trucker', onduty = true }, money = { cash = cash or 0, bank = bank or 1000 }, metadata = { rep = {} } }, Functions = {} }
    function p.Functions.GetRep(r) return p.PlayerData.metadata.rep[r] or 0 end
    function p.Functions.AddRep(r, n) p.PlayerData.metadata.rep[r] = (p.PlayerData.metadata.rep[r] or 0) + n end
    function p.Functions.RemoveMoney(kind, n)
        if p.PlayerData.money[kind] < n then return false end
        p.PlayerData.money[kind] = p.PlayerData.money[kind] - n
        return true
    end
    function p.Functions.AddMoney(kind, n) p.PlayerData.money[kind] = p.PlayerData.money[kind] + n return true end
    players[id] = p
    ents[1000 + id] = { type = 1, coords = pos }
    items[id] = {}
    return p
end

local function call(src, name, ...)
    local r = 'no answer'
    callbacks['vanta-truckerjob:server:' .. name](src, function(v) r = v end, ...)
    return r
end
local function at(id, pos) ents[1000 + id].coords = pos end
local function lastNote(id) for i = #notes, 1, -1 do if notes[i].id == id then return notes[i].text end end end

loadFile('../vanta-core/shared/locale.lua')
loadFile('locales/en.lua')
loadFile('config.lua')
loadFile('server/main.lua')
local T = TruckerJob

local L = Config.TruckerJobLocations
local garagePos = vector3(L['vehicle'].coords.x, L['vehicle'].coords.y, L['vehicle'].coords.z)
local shedPos = vector3(L['main'].coords.x, L['main'].coords.y, L['main'].coords.z)
local function storePos(run) return L['stores'][run.store.index].coords end

local A = join(1, garagePos, nil, 1000, 500)
join(2, garagePos, { name = 'unemployed', onduty = true })
join(3, garagePos, { name = 'trucker', onduty = false })
join(4, garagePos, nil, 0, 0)

-- ── the old holes ──
check('only truckers on duty get a truck', call(2, 'TakeTruck', 'benson') == nil and call(3, 'TakeTruck', 'benson') == nil)
check('no truck without the deposit', call(4, 'TakeTruck', 'benson') == nil and T.Run(4) == nil)
now = now + 5000
check('only trucks from the config (qb spawned whatever model the client sent)', call(1, 'TakeTruck', 'rhino') == nil and T.Run(1) == nil)
now = now + 5000
at(1, vector3(0, 0, 0))
check('only at the truck storage', call(1, 'TakeTruck', 'benson') == nil)
at(1, garagePos)
now = now + 5000
check('no payslip without deliveries (qb paid any number of drops the client sent)', call(1, 'Payslip') == nil and A.PlayerData.money.bank == 1000)
now = now + 5000

-- ── taking a truck ──
local info = call(1, 'TakeTruck', 'benson')
local run = T.Run(1)
check('a truck comes out', type(info) == 'table' and run and run.truck)
check('the deposit is taken from cash first', A.PlayerData.money.cash == 500 - Config.TruckerJobTruckDeposit and A.PlayerData.money.bank == 1000)
check('the server spawned the truck', ents[run.truck.veh] and ents[run.truck.veh].model == 'benson')
check('and gave the keys from the server', keyring[1][run.truck.plate])
check('the server chose the store', info.store == run.store.index and L['stores'][info.store] ~= nil)
now = now + 5000
check('one truck at a time', call(1, 'TakeTruck', 'rumpo') == nil)

-- ── boxes ──
local veh = run.truck.veh
local truck = ents[veh]
seats[1001] = veh
local function park() truck.coords = storePos(run) + vector3(0, 6, 0) end
local function behind() at(1, storePos(run) + vector3(0, 2, 0)) end
park()
behind()
check('can\'t take a box from inside the truck', call(1, 'TakeBox') == nil)
seats[1001] = nil
check('the drive to the store can\'t be instant (qb had no timing)', call(1, 'TakeBox') == nil and lastNote(1) == Lang:t('error.too_fast'))
now = now + run.store.minTime
truck.coords = garagePos
check('the truck must be at the store', call(1, 'TakeBox') == nil and lastNote(1) == Lang:t('error.truck_far'))
park()
at(1, storePos(run) + vector3(0, 30, 0))
check('you must be at the back of the truck', call(1, 'TakeBox') == nil)
behind()
local d = call(1, 'TakeBox')
check('a box takes server time', d == Config.BoxTime)
check('delivering before the box is out loses it', call(1, 'Deliver') == false and run.holding == nil)
d = call(1, 'TakeBox')
now = now + d
at(1, shedPos)
check('delivering from far away is refused (box kept)', call(1, 'Deliver') == nil and run.holding ~= nil)
at(1, storePos(run))
local firstStore, firstPay = run.store.index, run.store.pay
local r = call(1, 'Deliver')
check('the box is delivered', type(r) == 'table')

local function doStore()
    local result
    while run.store and run.store.left > 0 do
        park()
        behind()
        local t = call(1, 'TakeBox')
        if not t then return nil end
        now = now + t
        at(1, storePos(run))
        result = call(1, 'Deliver')
    end
    return result
end
if not r.finished then r = doStore() end
check('a finished store moves on to a new one', r and r.finished and run.store and run.store.index ~= firstStore)
check('the store pay comes from the server\'s distance', run.earned == firstPay and firstPay == T.PayFor(garagePos, firstStore))
check('the shop is restocked on the server', fired[#fired] and fired[#fired].name == Config.RestockEvent and fired[#fired].args[1] == L['stores'][firstStore].name)
local expected = Config.Pay.Base + Config.Pay.PerKm * (#(L['stores'][firstStore].coords - garagePos) / 1000)
check('pay = base + per km', firstPay == math.floor(expected))

-- ── the payslip ──
at(1, vector3(0, 0, 0))
now = now + 5000
check('the payslip only at the shed', call(1, 'Payslip') == nil)
at(1, shedPos)
now = now + 5000
local before = A.PlayerData.money.bank
local paid = call(1, 'Payslip')
local want = math.floor(firstPay - firstPay * Config.Pay.TaxPercent / 100)
check('the payslip pays what the server counted, minus tax', paid and paid.paid == want and A.PlayerData.money.bank == before + want)
check('and adds trucker reputation', A.PlayerData.metadata.rep.trucker == 1)
now = now + 5000
check('no second payslip', call(1, 'Payslip') == nil and A.PlayerData.money.bank == before + want)

-- ── bonus over 5 stores ──
now = now + 600000
run.store.since = -math.huge -- the drive to the current store already happened
for _ = 1, 5 do
    now = now + 600000
    doStore()
end
check('five more stores', run.drops == 5)
local earned = run.earned
at(1, shedPos)
now = now + 5000
before = A.PlayerData.money.bank
paid = call(1, 'Payslip')
local bonus = earned + earned * Config.Pay.BonusPercent / 100
check('5+ stores get the bonus', paid and paid.paid == math.floor(bonus - bonus * Config.Pay.TaxPercent / 100))

-- ── reload after MaxDrops ──
local oldMax = Config.TruckerJobMaxDrops
Config.TruckerJobMaxDrops = run.sinceReload + 1
now = now + 600000
r = doStore()
check('after the max drops you go back to reload', r and r.returning and run.store == nil)
check('and get no more boxes', call(1, 'TakeBox') == nil)
at(1, shedPos)
now = now + 5000
paid = call(1, 'Payslip')
check('the payslip at the shed reloads the truck', paid and paid.route and paid.route.store and run.store)
Config.TruckerJobMaxDrops = oldMax

-- ── returning the truck ──
truck.coords = garagePos
at(1, garagePos)
local plate = run.truck.plate
check('only the driver returns the truck', call(1, 'ReturnTruck') == nil and ents[veh])
seats[1001] = veh
local cash = A.PlayerData.money.cash
check('returning the truck', call(1, 'ReturnTruck') == true)
check('refunds the deposit and deletes the truck', A.PlayerData.money.cash == cash + Config.TruckerJobTruckDeposit and ents[veh] == nil and not keyring[1][plate])
seats[1001] = nil
check('no deposit twice', call(1, 'ReturnTruck') == nil and A.PlayerData.money.cash == cash + Config.TruckerJobTruckDeposit)

-- ── hourly limit ──
now = now + 5000
call(1, 'TakeTruck', 'benson')
run = T.Run(1)
truck = ents[run.truck.veh]
Config.MaxStoresPerHour = 0
now = now + 600000
local e0 = run.earned
doStore()
local warned = false
for _, n in ipairs(notes) do if n.id == 1 and n.text == Lang:t('error.store_limit') then warned = true end end
check('stores past the hourly limit aren\'t paid', run.earned == e0 and run.drops == 0 and warned)
Config.MaxStoresPerHour = 30

-- ── reputation ──
Config.TruckerJobVehicles.pounder.rep = 1000
local list = call(1, 'Trucks')
local locked
for _, v in ipairs(list) do if v.model == 'pounder' then locked = v.locked end end
check('trucks above your reputation are locked', locked == true)
local B = join(5, garagePos, nil, 1000, 500)
now = now + 5000
check('and can\'t be taken', call(5, 'TakeTruck', 'pounder') == nil and B.PlayerData.money.cash == 500)

-- ── failed spawn ──
local C = join(6, garagePos, nil, 1000, 500)
spawnFails = true
local mine = T.Run(1).truck.veh
local saved = ents[mine]
ents[mine] = nil -- free the spot
check('a truck that fails to spawn refunds the deposit', call(6, 'TakeTruck', 'benson') == nil and C.PlayerData.money.cash == 500)
ents[mine] = saved
spawnFails = false

-- ── leaving ──
_G.source = 1
handlers['playerDropped']()
_G.source = nil
check('leaving removes the truck and the run', ents[mine] == nil and T.Run(1) == nil)

-- ── every text key exists ──
for _, file in ipairs({ 'server/main.lua', 'client/main.lua', 'lib/client.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a')
    f:close()
    for key in src:gmatch("Lang:t%('([%w_%.]+)'") do check('English has ' .. key, Lang:t(key) ~= key) end
    for key in src:gmatch("notify%(src, '([%w_%.]+)'") do check('English has ' .. key, Lang:t(key) ~= key) end
end

realPrint(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
