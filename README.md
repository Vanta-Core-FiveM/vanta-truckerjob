# vanta-truckerjob

The trucker job for [Vanta Core](https://github.com/Vanta-Core-FiveM/vanta-core). Forked from qb-truckerjob.

- **Trucks:** at the truck storage, pick a van or box truck (a deposit comes off your cash, or your bank). Bigger
  trucks can need trucker reputation (one point per store delivered).
- **Deliveries:** the server sends you to a store. Park at the back, open the cargo doors, take a box out and
  carry it to the store's door. Each store wants 1-3 boxes.
- **Pay by distance:** every store pays a base amount plus an amount per kilometre driven from the last stop
  (the depot or the previous store), worked out by the server. Five or more stores on one payslip earn a bonus;
  a tax comes off. Collect your payslip at the truck shed.
- **Reloading:** after `Config.TruckerJobMaxDrops` stores you return to the station; the payslip there reloads
  the truck for the next round.
- **Returning the truck:** drive it back into the truck storage to get the deposit back.
- **Shops:** a delivered store is restocked through `qb-shops:server:RestockShopItems` when a shops resource
  is running. A cryptostick can turn up at a finished store (optional).
- Uses vanta-target by default, with `[E]` prompts when `UseTarget` is off, and a Vanta UI menu.

## Requirements

- [vanta-core](https://github.com/Vanta-Core-FiveM/vanta-core) (the `trucker` job is in its shared jobs)
- Optional: [vanta-target](https://github.com/Vanta-Core-FiveM/vanta-target),
  [vanta-vehiclekeys](https://github.com/Vanta-Core-FiveM/vanta-vehiclekeys) (truck keys),
  [vanta-inventory](https://github.com/Vanta-Core-FiveM/vanta-inventory) (cryptosticks), a shops resource
  (restocking), a fuel resource (LegacyFuel, cdn-fuel, ps-fuel or qb-fuel)

## Installation

Put this folder in your `resources` directory and add, after `vanta-core`:

```cfg
ensure vanta-truckerjob
```

It also answers to the `qb-truckerjob` name. Settings are in `config.lua`: the trucks, the deposit, the stores
(with their shop names for restocking), the pay (`Config.Pay`) and the anti-cheat limits.

### For other resources

A shops resource can listen for the restock on the server:

```lua
AddEventHandler('qb-shops:server:RestockShopItems', function(shopName) --[[ refill that shop ]] end)
```

(the event name is `Config.RestockEvent`; it's only sent by this resource's server, never by a client).

## Security

The server owns every delivery run. A client can only ask for a truck, a box, a delivery, its payslip or to
return the truck:

- **Job and duty:** checked on the server for the truck and every box.
- **The truck:** only models from the config, only at the truck storage, only with the reputation they need,
  spawned by the server with keys from the server, deleted when it's returned or you leave.
- **The deposit:** taken and refunded by the server, and only refunded for the truck the server spawned, driven
  back into the truck storage by you.
- **Stores:** chosen by the server. You must be out of the truck and at its back to take a box (the truck parked
  at the store), and at the store's door to deliver it.
- **Timing:** taking a box out takes a server-checked time, and the drive to a store can't be faster than
  `Config.MinSecondsPerStore` or the distance at `Config.MaxAverageSpeed`.
- **Pay:** counted on the server per store, from config coordinates only; nothing the client sends changes it.
  `Config.MaxStoresPerHour` caps the stores paid per character per hour.

### Changes from qb-truckerjob

- **Unlimited pay:** `qb-trucker:server:01101110` paid for whatever number of drops the client sent (up to 20
  drops, $500 each, plus the bonus) every time it was called. A cheater could call it in a loop.
- **Unlimited cryptosticks:** `qb-trucker:server:nano` gave a 26% chance at a cryptostick on every call, with
  no job, route or anything else checked.
- **Any vehicle, any deposit:** `qb-trucker:server:DoBail` spawned whatever vehicle name the client sent, and
  the refund only checked that a deposit was once paid, not that a truck came back.
- Deliveries, boxes and the "store reached" check all ran on the client; the server never knew where the
  player or the truck were.
- The stores only came from qb-shops (`qb-shops:server:SetShopList`), so without qb-shops there were no
  deliveries at all; the store list is now in the config. Restocking was a client event to qb-shops.
- `AddJobReputation` (not in Vanta Core) errored before the pay; reputation now uses `AddRep`.
- Replaced PolyZone, qb-menu, qb-target and the progressbar with the Vanta UI menu, vanta-target and a built-in
  progress bar. LegacyFuel is no longer required. GTA colour codes were removed from the prompt texts.

## Testing

```sh
lua tools/test_server.lua
```

Runs the server code against fake natives (81 checks: the old holes, the truck and its deposit, keys, stores,
box timing and positions, distance pay, the bonus and tax, reloading, returning the truck, the hourly limit,
reputation, failed spawns, leaving the server and every text key).

## Credits

Based on qb-truckerjob by Kakarot and the QBCore Framework team; their history is kept in this repository's git log.

## License

GPL-3.0, like qb-truckerjob (see LICENSE).
