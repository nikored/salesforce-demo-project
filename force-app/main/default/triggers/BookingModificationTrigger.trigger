/**
 * Logic-less trigger on Booking_Modification_Requested__e: delegates to
 * BookingModificationTriggerHandler for bulk enqueue.
 */
trigger BookingModificationTrigger on Booking_Modification_Requested__e(
  after insert
) {
  BookingModificationTriggerHandler.handle(Trigger.new);
}
