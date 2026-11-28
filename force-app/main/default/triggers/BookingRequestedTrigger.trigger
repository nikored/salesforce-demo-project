/**
 * Logic-less trigger on Booking_Requested__e (ProjectGoals §4): delegates to
 * BookingRequestedTriggerHandler, which bulkifies the booking ids and enqueues
 * the confirmation queueable.
 */
trigger BookingRequestedTrigger on Booking_Requested__e(after insert) {
  BookingRequestedTriggerHandler.handle(Trigger.new);
}
