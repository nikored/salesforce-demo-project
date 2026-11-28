// Post-deploy: grant Booking_API_Access (incl. SondaHub_ExtCred) to Automated
// Process so Booking_Requested__e → BookingConfirmationQueueable callouts work.
// sf apex run --file scripts/apex/post/assignBookingApiAccessToAutomatedProcess.apex -o target-org
PermissionSet ps = [
  SELECT Id
  FROM PermissionSet
  WHERE Name = 'Booking_API_Access'
  LIMIT 1
];
User autoUser = [
  SELECT Id
  FROM User
  WHERE Alias = 'autoproc'
  LIMIT 1
];
List<PermissionSetAssignment> existing = [
  SELECT Id
  FROM PermissionSetAssignment
  WHERE PermissionSetId = :ps.Id AND AssigneeId = :autoUser.Id
  LIMIT 1
];
if (existing.isEmpty()) {
  insert new PermissionSetAssignment(
    PermissionSetId = ps.Id,
    AssigneeId = autoUser.Id
  );
  System.debug(
    LoggingLevel.INFO,
    'Assigned Booking_API_Access to Automated Process'
  );
} else {
  System.debug(
    LoggingLevel.INFO,
    'Booking_API_Access already assigned to Automated Process'
  );
}
