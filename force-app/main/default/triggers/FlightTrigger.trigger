/**
 * Logic-less trigger on Flight__c (ProjectGoals §4): delegates to
 * FlightTriggerHandler, which assigns an origin-home aircraft when a flight
 * becomes Published without one.
 */
trigger FlightTrigger on Flight__c(before insert, before update) {
  FlightTriggerHandler.handleBefore(Trigger.new, Trigger.oldMap);
}
