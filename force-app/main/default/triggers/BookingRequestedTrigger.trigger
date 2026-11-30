/**
 * Logic-less trigger on Booking_Requested__e (ProjectGoals §4): delegates to
 * BookingRequestedTriggerHandler, which bulkifies payload events into
 * BookingIntakeQueueable and Booking_Id events into confirmation.
 */
trigger BookingRequestedTrigger on Booking_Requested__e(after insert) {
  BookingRequestedTriggerHandler.handle(Trigger.new);
}
