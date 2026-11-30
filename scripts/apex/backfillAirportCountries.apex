/**
 * One-shot: link local Airport__c rows to Country_Profile__c using SondaHub
 * ListAirports for every cached country. Callouts first, then DML, then flush.
 * Run after deploying the FlightSchedulingService Country__c cache fix so
 * Ticket Sales can resolve airports by ISO-2 without re-checking each route.
 *
 *   sf apex run --file scripts/apex/backfillAirportCountries.apex
 */
List<Country_Profile__c> countries = [
  SELECT Id, ISO2__c
  FROM Country_Profile__c
  WHERE ISO2__c != NULL
];
if (countries.isEmpty()) {
  System.debug('No Country_Profile__c rows; nothing to backfill.');
  return;
}

IFlightSoapGateway gateway = new SondaFlightsGateway();
AirportDao airportDao = new AirportDao();
Map<String, Id> countryIdByIso2 = new Map<String, Id>();
Map<String, List<AirportData>> airportsByIso2 = new Map<String, List<AirportData>>();

for (Country_Profile__c country : countries) {
  String iso2 = country.ISO2__c.trim().toUpperCase();
  countryIdByIso2.put(iso2, country.Id);
  airportsByIso2.put(iso2, gateway.listAirports(iso2));
}

Integer linked = 0;
for (String iso2 : airportsByIso2.keySet()) {
  Id countryId = countryIdByIso2.get(iso2);
  for (AirportData data : airportsByIso2.get(iso2)) {
    if (String.isBlank(data.iata)) {
      continue;
    }
    Airport__c record = data.toRecord();
    record.Country__c = countryId;
    airportDao.upsertByIata(record);
    linked++;
  }
}

SondaFlightsGateway.flush();
System.debug(
  'Backfilled Country__c on ' +
    linked +
    ' airport upsert(s) across ' +
    countries.size() +
    ' countries.'
);
