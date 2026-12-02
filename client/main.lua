-- The trucker job on the client: blips, the truck menu, the store marker, carrying boxes and the prompts.
-- The server chooses the stores, counts the boxes, checks positions and timing, and works out the pay;
-- this file only asks and shows the answer.

local PlayerJob = {}
local truck, truckModel = nil, nil
local route = nil        -- { store, boxes } from the server, or { returning = true }
local hasBox, busy = false, false
local storeBlip, shedBlip, garageBlip = nil, nil, nil
local prompt = nil       -- [E] action at the shed or the garage (no target)

local function isTrucker()
    return PlayerJob and PlayerJob.name == Config.Jobname and (not Config.RequireDuty or PlayerJob.onduty)
end

local function removeBlip(blip) if blip and DoesBlipExist(blip) then RemoveBlip(blip) end end

-- ── Blips and the store ────────────────────────────────────────────────────

local function refreshBlips()
    removeBlip(shedBlip)
    removeBlip(garageBlip)
    shedBlip, garageBlip = nil, nil
    if PlayerJob and PlayerJob.name == Config.Jobname then
        local L = Config.TruckerJobLocations
        shedBlip = Util.Blip(L['main'].coords, 479, 5, L['main'].label, false, true)
        garageBlip = Util.Blip(L['vehicle'].coords, 326, 5, L['vehicle'].label, false, true)
    end
end

local takeBox, deliver

local function clearStore()
    removeBlip(storeBlip)
    storeBlip = nil
    if Config.UseTarget then
        exports['vanta-target']:RemoveZone('vanta_trucker_store')
        if truck and DoesEntityExist(truck) then exports['vanta-target']:RemoveTargetEntity(truck) end
    end
end

local function showRoute(info)
    clearStore()
    if not info then route = nil return end
    route = info
    if info.returning then
        storeBlip = Util.Blip(Config.TruckerJobLocations['main'].coords, 1, 5, Config.TruckerJobLocations['main'].label, true)
        return Util.Notify(Lang:t('mission.return_to_station'))
    end
    local store = Config.TruckerJobLocations['stores'][info.store]
    storeBlip = Util.Blip(store.coords, 1, 3, store.label, true)
    if Config.UseTarget then
        exports['vanta-target']:AddCircleZone('vanta_trucker_store', store.coords, 2.5, { name = 'vanta_trucker_store', useZ = true }, {
            options = { { label = Lang:t('info.deliver'), icon = 'fa-solid fa-box', action = function() CreateThread(deliver) end, canInteract = function() return hasBox and not busy end } },
            distance = 3.0,
        })
        if truck then
            exports['vanta-target']:AddTargetEntity(truck, {
                options = { { label = Lang:t('mission.take_box'), icon = 'fa-solid fa-box-open', action = function() CreateThread(takeBox) end, canInteract = function() return route and route.store and not hasBox and not busy end } },
                distance = 3.0,
            })
        end
    end
end

-- ── Boxes ──────────────────────────────────────────────────────────────────

local function backDoorsOpen()
    local spec = Config.TruckerJobVehicles[truckModel]
    if not spec then return false end
    for _, door in ipairs(spec.cargodoors) do
        if GetVehicleDoorAngleRatio(truck, door) <= 0.0 then return false end
    end
    return true
end

local function carry(on)
    local ped = PlayerPedId()
    hasBox = on
    if on and Util.LoadAnimDict('anim@heists@box_carry@') then
        TaskPlayAnim(ped, 'anim@heists@box_carry@', 'idle', 5.0, -1, -1, 50, 0, false, false, false)
    else
        StopAnimTask(ped, 'anim@heists@box_carry@', 'idle', 1.0)
    end
end

takeBox = function()
    if hasBox or busy or not route or not route.store or not truck then return end
    if IsPedInAnyVehicle(PlayerPedId(), false) then return Util.Notify(Lang:t('error.get_out_vehicle'), 'error') end
    if not backDoorsOpen() then return Util.Notify(Lang:t('error.backdoors_not_open'), 'error') end
    busy = true
    local duration = Core.Functions.TriggerCallback('vanta-truckerjob:server:TakeBox')
    if not duration then busy = false return end
    Util.Progress({
        name = 'work_carrybox',
        label = Lang:t('mission.take_box'),
        duration = duration,
        disableMovement = true,
        disableCarMovement = true,
        anim = { dict = 'anim@gangops@facility@servers@', clip = 'hotwire', flags = 16 },
    }, function()
        busy = false
        carry(true)
    end, function()
        busy = false
        TriggerServerEvent('vanta-truckerjob:server:DropBox')
        Util.Notify(Lang:t('error.cancelled'), 'error')
    end)
end

deliver = function()
    if not hasBox or busy then return end
    busy = true
    local result = Core.Functions.TriggerCallback('vanta-truckerjob:server:Deliver')
    busy = false
    if result == nil then return end -- too far from the door: keep the box
    carry(false)
    if not result then return end
    if not result.finished then
        route.boxes = result.left
        return Util.Notify(Lang:t('mission.another_box'))
    end
    if result.returning then
        showRoute(result)
    else
        Util.Notify(Lang:t('mission.goto_next_point'))
        showRoute(result)
    end
end

-- ── Truck storage and the shed ─────────────────────────────────────────────

local function setupTruck(info)
    local veh = Util.NetVehicle(info.netId)
    if not veh then return end
    truck, truckModel = veh, info.model
    SetVehicleLivery(veh, 1)
    SetVehicleColours(veh, 122, 122)
    Util.Fuel(veh)
    SetVehicleEngineOn(veh, true, true, false)
end

local function garage()
    if not isTrucker() then return Util.Notify(Lang:t('error.job'), 'error') end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then
        if Core.Functions.TriggerCallback('vanta-truckerjob:server:ReturnTruck') then
            clearStore()
            carry(false)
            truck, truckModel, route = nil, nil, nil
            Util.Notify(Lang:t('mission.job_completed'), 'success')
        end
        return
    end
    local list = Core.Functions.TriggerCallback('vanta-truckerjob:server:Trucks')
    if not list then return end
    local items = {}
    for i, v in ipairs(list) do
        items[i] = { label = v.label, sub = v.locked and Lang:t('menu.needs_rep', { value = v.rep }) or Lang:t('menu.deposit', { value = Config.TruckerJobTruckDeposit }), disabled = v.locked }
    end
    Util.OpenMenu(Lang:t('menu.header'), items, function(index)
        local pick = list[index]
        if not pick or pick.locked then return end
        local info = Core.Functions.TriggerCallback('vanta-truckerjob:server:TakeTruck', pick.model)
        if not info then return end
        setupTruck(info)
        showRoute(info)
    end)
end

local function payslip()
    local result = Core.Functions.TriggerCallback('vanta-truckerjob:server:Payslip')
    if result and result.route then showRoute(result.route) end
end

-- ── Prompts, the store marker ──────────────────────────────────────────────

CreateThread(function()
    local shown = nil
    while true do
        local sleep = 750
        local text = nil
        if PlayerJob and PlayerJob.name == Config.Jobname then
            local pos = GetEntityCoords(PlayerPedId())
            local L = Config.TruckerJobLocations
            if not Config.UseTarget then
                if #(pos - L['main'].coords.xyz) < 2.5 then
                    sleep, text, prompt = 0, Lang:t('info.payslip_e'), payslip
                elseif #(pos - L['vehicle'].coords.xyz) < Config.GarageDistance then
                    sleep, text, prompt = 0, IsPedInAnyVehicle(PlayerPedId(), false) and Lang:t('info.store_truck_e') or Lang:t('info.trucks_e'), garage
                else
                    prompt = nil
                end
            end
            if route and route.store then
                local store = L['stores'][route.store].coords
                local d = #(pos - store)
                if d < 50.0 then
                    sleep = 0
                    DrawMarker(2, store.x, store.y, store.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3, 0.2, 0.15, 200, 0, 0, 222, false, false, 0, true, nil, nil, false)
                    if not Config.UseTarget and not busy then
                        if hasBox and d < Config.DeliverDistance then
                            text, prompt = Lang:t('info.deliver_e'), deliver
                        elseif not hasBox and truck and DoesEntityExist(truck) and not IsPedInAnyVehicle(PlayerPedId(), false)
                            and #(pos - GetEntityCoords(truck)) < (Config.TruckerJobVehicles[truckModel] or { trunkpos = 3 }).trunkpos + 1.5 then
                            text, prompt = Lang:t('info.take_box_e'), takeBox
                        end
                    end
                end
            end
            if prompt and text and IsControlJustReleased(0, 38) then CreateThread(prompt) end
        end
        if text ~= shown then
            if text then exports['vanta-core']:DrawText(text, 'left') else exports['vanta-core']:HideText() end
            shown = text
        end
        if not text then prompt = nil end
        Wait(sleep)
    end
end)

local function addTargets()
    if not Config.UseTarget then return end
    while GetResourceState('vanta-target') ~= 'started' do Wait(100) end -- target points need it running
    local L = Config.TruckerJobLocations
    exports['vanta-target']:AddBoxZone('vanta_trucker_shed', L['main'].coords.xyz, 3.0, 3.0, { name = 'vanta_trucker_shed', heading = L['main'].coords.w, minZ = L['main'].coords.z - 2, maxZ = L['main'].coords.z + 2 }, {
        options = { { label = Lang:t('info.payslip'), icon = 'fa-solid fa-file-invoice-dollar', action = function() CreateThread(payslip) end, job = Config.Jobname } },
        distance = 2.5,
    })
    exports['vanta-target']:AddBoxZone('vanta_trucker_garage', L['vehicle'].coords.xyz, 6.0, 6.0, { name = 'vanta_trucker_garage', heading = L['vehicle'].coords.w, minZ = L['vehicle'].coords.z - 2, maxZ = L['vehicle'].coords.z + 3 }, {
        options = { { label = Lang:t('info.trucks'), icon = 'fa-solid fa-truck', action = function() CreateThread(garage) end, job = Config.Jobname } },
        distance = 6.0,
    })
end

-- ── Player and job ─────────────────────────────────────────────────────────

local function refreshJob()
    local data = Core.Functions.GetPlayerData() or {}
    PlayerJob = data.job or {}
    refreshBlips()
end

local function reset()
    clearStore()
    carry(false)
    truck, truckModel, route = nil, nil, nil
end

RegisterNetEvent('Vanta:Client:OnPlayerLoaded', function() SetTimeout(1000, refreshJob) end)
RegisterNetEvent('Vanta:Client:OnPlayerUnload', function()
    reset()
    PlayerJob = {}
    refreshBlips()
end)
RegisterNetEvent('Vanta:Client:OnJobUpdate', function(job)
    PlayerJob = job or {}
    refreshBlips()
end)
RegisterNetEvent('Vanta:Client:SetDuty', function(duty)
    if PlayerJob then PlayerJob.onduty = duty == true end
end)

AddEventHandler('onClientResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if LocalPlayer.state.isLoggedIn then refreshJob() end
    addTargets()
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    carry(false)
    exports['vanta-core']:HideText()
end)
