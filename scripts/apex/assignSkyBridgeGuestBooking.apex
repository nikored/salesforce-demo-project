// Assign SkyBridge_Guest_Booking (+ Rest_Countries_Access for callout principal)
// to the SkyBridge Experience guest user. Do not assign Country_Explorer —
// guest licenses cannot take Edit on Country_Profile__c.
// Usage: sf apex run --file scripts/apex/assignSkyBridgeGuestBooking.apex --target-org <alias>
String guestUsername = 'skybridge@00dg700000resvtean.org.force.com';
List<String> permsetNames = new List<String>{
  'SkyBridge_Guest_Booking',
  'Rest_Countries_Access'
};

User guest = [
  SELECT Id, Username
  FROM User
  WHERE Username = :guestUsername
  LIMIT 1
];

Map<String, Id> permsetByName = new Map<String, Id>();
for (PermissionSet ps : [
  SELECT Id, Name
  FROM PermissionSet
  WHERE Name IN :permsetNames
]) {
  permsetByName.put(ps.Name, ps.Id);
}

Set<Id> already = new Set<Id>();
for (PermissionSetAssignment psa : [
  SELECT PermissionSetId
  FROM PermissionSetAssignment
  WHERE
    AssigneeId = :guest.Id
    AND PermissionSetId IN :permsetByName.values()
]) {
  already.add(psa.PermissionSetId);
}

List<PermissionSetAssignment> toInsert = new List<PermissionSetAssignment>();
for (String name : permsetNames) {
  Id psId = permsetByName.get(name);
  if (psId == null) {
    System.debug('Missing permission set: ' + name);
    continue;
  }
  if (already.contains(psId)) {
    System.debug('Already assigned: ' + name);
    continue;
  }
  toInsert.add(
    new PermissionSetAssignment(AssigneeId = guest.Id, PermissionSetId = psId)
  );
}
if (!toInsert.isEmpty()) {
  insert toInsert;
}
System.debug(
  'Guest user ' + guest.Username + ' assignments processed: ' + toInsert.size()
);
