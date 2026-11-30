// Assign Ticket_Sales_Access to the FSM ticket-sales user.
// Usage: sf apex run --file scripts/apex/assignTicketSalesAccess.apex --target-org <alias>
String username = 'nicolasgomezredondo.cf70d9a33460@agentforce.com';
PermissionSet ps = [
  SELECT Id
  FROM PermissionSet
  WHERE Name = 'Ticket_Sales_Access'
  LIMIT 1
];
User u = [SELECT Id FROM User WHERE Username = :username LIMIT 1];
List<PermissionSetAssignment> existing = [
  SELECT Id
  FROM PermissionSetAssignment
  WHERE AssigneeId = :u.Id AND PermissionSetId = :ps.Id
];
if (existing.isEmpty()) {
  insert new PermissionSetAssignment(
    AssigneeId = u.Id,
    PermissionSetId = ps.Id
  );
  System.debug('Assigned Ticket_Sales_Access to ' + username);
} else {
  System.debug('Ticket_Sales_Access already assigned to ' + username);
}
