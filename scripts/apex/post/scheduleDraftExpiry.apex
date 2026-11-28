// Post-deploy: register the booking saga recovery sweep (every 30 minutes).
// Pair with scripts/apex/pre/abortDraftExpiry.apex before deploy.
// sf apex run --file scripts/apex/post/scheduleDraftExpiry.apex -o target-org
Id jobId = DraftExpirySchedulable.scheduleDefault();
System.debug(LoggingLevel.INFO, 'Scheduled DraftExpirySchedulable as ' + jobId);
