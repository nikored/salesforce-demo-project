// Post-deploy: register the booking saga recovery sweep (every 30 minutes).
// sf apex run --file scripts/apex/scheduleDraftExpiry.apex -o dev_org
Id jobId = DraftExpirySchedulable.scheduleDefault();
System.debug(LoggingLevel.INFO, 'Scheduled DraftExpirySchedulable as ' + jobId);
