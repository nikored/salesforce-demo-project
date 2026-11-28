// Pre-deploy: abort SkyBridge draft-expiry CronTriggers (and queued async
// executions) so Apex can deploy without "jobs pending or in progress".
// Job names must match DraftExpirySchedulable.JOB_NAME_* (hardcoded so this
// script does not depend on deploying that class first).
// sf apex run --file scripts/apex/pre/abortDraftExpiry.apex -o target-org
Set<String> names = new Set<String>{
  'SkyBridge Draft Expiry Sweep :00',
  'SkyBridge Draft Expiry Sweep :30'
};
Integer abortedCron = 0;
for (CronTrigger existing : [
  SELECT Id, CronJobDetail.Name
  FROM CronTrigger
  WHERE CronJobDetail.Name IN :names
]) {
  System.abortJob(existing.Id);
  abortedCron++;
  System.debug(
    LoggingLevel.INFO,
    'Aborted CronTrigger ' +
      existing.Id +
      ' (' +
      existing.CronJobDetail.Name +
      ')'
  );
}
System.debug(
  LoggingLevel.INFO,
  'Aborted ' + abortedCron + ' DraftExpiry CronTrigger(s)'
);

Integer abortedAsync = 0;
for (AsyncApexJob job : [
  SELECT Id, Status
  FROM AsyncApexJob
  WHERE
    ApexClass.Name = 'DraftExpirySchedulable'
    AND Status IN ('Queued', 'Holding', 'Preparing', 'Processing')
]) {
  try {
    System.abortJob(job.Id);
    abortedAsync++;
    System.debug(
      LoggingLevel.INFO,
      'Aborted AsyncApexJob ' + job.Id + ' (' + job.Status + ')'
    );
  } catch (Exception e) {
    System.debug(
      LoggingLevel.WARN,
      'Could not abort AsyncApexJob ' + job.Id + ': ' + e.getMessage()
    );
  }
}
System.debug(
  LoggingLevel.INFO,
  'Aborted ' + abortedAsync + ' DraftExpiry AsyncApexJob(s)'
);
