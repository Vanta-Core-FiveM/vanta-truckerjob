local Translations = {
    error = {
        no_deposit = '$%{value} Deposit Required',
        cancelled = 'Cancelled',
        vehicle_not_correct = 'This is not a commercial vehicle!',
        no_driver = 'You must be the driver to do this..',
        no_work_done = 'You haven\'t done any work yet..',
        backdoors_not_open = 'The backdoors of the vehicle aren\'t open',
        get_out_vehicle = 'You need to step out of the vehicle to perform this action',
        too_far_from_trunk = 'You need to grab the boxes from the trunk of your vehicle',
        too_far_from_delivery = 'You need to be closer to the delivery point',
        job = 'You need to be a trucker on duty',
        have_truck = 'You already have a truck out',
        no_rep = 'You don\'t have enough trucker reputation for this one',
        spot_taken = 'Something is parked in the truck spot',
        no_truck = 'Your truck is gone',
        truck_far = 'Park the truck at the store',
        too_fast = 'You got here suspiciously fast',
        store_limit = 'You\'ve done enough deliveries for this hour, this one isn\'t paid',
        not_at_storage = 'Bring the truck back to the truck storage',
    },
    success = {
        paid_with_cash = '$%{value} Deposit Paid With Cash',
        paid_with_bank = '$%{value} Deposit Paid From Bank',
        refund_to_cash = '$%{value} Deposit Returned In Cash',
        you_earned = 'You Earned $%{value}',
    },
    menu = {
        header = 'Available Trucks',
        deposit = '$%{value} deposit',
        needs_rep = 'Needs %{value} trucker reputation',
    },
    mission = {
        take_box = 'Take A Box Of Products',
        another_box = 'Get another Box Of Products',
        goto_next_point = 'You Have Delivered All Products, To The Next Point',
        return_to_station = 'You Have Delivered All Products, Return to Station',
        job_completed = 'Truck returned, collect your payslip at the shed',
    },
    info = {
        deliver_e = '[E] Deliver Products',
        deliver = 'Deliver Products',
        take_box_e = '[E] Take a box',
        payslip = 'Payslip',
        payslip_e = '[E] Payslip',
        trucks = 'Trucks',
        trucks_e = '[E] Trucks',
        store_truck_e = '[E] Return the truck',
    },
    progress = {
        cancel_hint = '[X] Cancel',
    },
}

Lang = Lang or Locale:new({
    phrases = Translations,
    warnOnMissing = true
})
