/**
 * Seeds a full mock SkyBridge org: ≥5 parents with ≥10 children each for
 * Country→Airport, Airline→Aircraft, Flight→Crew_Assignment, Booking→Ticket.
 * Every createable custom field is populated; lookups/MD fields are wired.
 *
 * Run: sf apex run --file scripts/apex/addTestData.apex
 */
final Integer PARENTS = 5;
final Integer CHILDREN = 10;
final String RUN = String.valueOf(Datetime.now().getTime()).right(8);

final List<String> ISO2 = new List<String>{ 'NO', 'SE', 'DK', 'FI', 'IS' };
final List<String> COUNTRY_NAMES = new List<String>{
  'Norway',
  'Sweden',
  'Denmark',
  'Finland',
  'Iceland'
};
final List<String> OFFICIAL_NAMES = new List<String>{
  'Kingdom of Norway',
  'Kingdom of Sweden',
  'Kingdom of Denmark',
  'Republic of Finland',
  'Iceland'
};
final List<String> REGIONS = new List<String>{
  'Europe',
  'Europe',
  'Europe',
  'Europe',
  'Europe'
};
final List<String> CURRENCIES = new List<String>{
  'Norwegian krone (NOK)',
  'Swedish krona (SEK)',
  'Danish krone (DKK)',
  'Euro (EUR)',
  'Icelandic króna (ISK)'
};
final List<String> LANGUAGES = new List<String>{
  'Norwegian',
  'Swedish',
  'Danish',
  'Finnish, Swedish',
  'Icelandic'
};
final List<String> CALLING = new List<String>{
  '+47',
  '+46',
  '+45',
  '+358',
  '+354'
};
final List<String> TIMEZONES = new List<String>{
  'UTC+01:00',
  'UTC+01:00',
  'UTC+01:00',
  'UTC+02:00',
  'UTC+00:00'
};
final List<String> AIRLINE_CODES = new List<String>{
  'XA',
  'XB',
  'XC',
  'XD',
  'XE'
};
final List<String> AIRLINE_NAMES = new List<String>{
  'Nordic Sky',
  'Baltic Wings',
  'Fjord Air',
  'Aurora Link',
  'Saga Jet'
};
final List<String> ALLIANCES = new List<String>{
  'Star Alliance',
  'Oneworld',
  'SkyTeam',
  'None',
  'Star Alliance'
};
final List<String> MODELS = new List<String>{
  'A320neo',
  'A330-300',
  'B737-800',
  'B777-300ER',
  'E190-E2'
};
final List<String> TYPE_RATINGS = new List<String>{
  'A320',
  'A330',
  'B737',
  'B777',
  'E190'
};
final List<String> CREW_ROLES = new List<String>{
  'Captain',
  'First Officer',
  'Purser',
  'Flight Attendant',
  'Flight Attendant',
  'Flight Attendant',
  'Flight Attendant',
  'Flight Attendant',
  'Flight Attendant',
  'Flight Attendant'
};
final List<String> BOOKING_SOURCES = new List<String>{
  'Portal',
  'Agent',
  'API',
  'Portal',
  'Agent'
};
final List<String> BOOKING_STATUSES = new List<String>{
  'Confirmed',
  'Pending',
  'Draft',
  'Confirmed',
  'Confirmed'
};
final List<String> CABINS = new List<String>{ 'Economy', 'Business', 'First' };
final List<String> FIRST_NAMES = new List<String>{
  'Alex',
  'Blake',
  'Casey',
  'Dana',
  'Eden',
  'Finn',
  'Gray',
  'Harper',
  'Indie',
  'Jules'
};
final List<String> LAST_NAMES = new List<String>{
  'Andersen',
  'Berg',
  'Carlsen',
  'Dahl',
  'Ek',
  'Frost',
  'Gustaf',
  'Holm',
  'Iversen',
  'Jensen'
};

Id runningUserId = UserInfo.getUserId();

// --- Countries (5) ---
List<Country_Profile__c> countries = new List<Country_Profile__c>();
for (Integer i = 0; i < PARENTS; i++) {
  countries.add(
    new Country_Profile__c(
      Name = COUNTRY_NAMES[i],
      Official_Name__c = OFFICIAL_NAMES[i],
      ISO2__c = ISO2[i],
      Region__c = REGIONS[i],
      Currencies__c = CURRENCIES[i],
      Languages__c = LANGUAGES[i],
      Calling_Code__c = CALLING[i],
      Timezones__c = TIMEZONES[i],
      Driving_Side__c = 'Right',
      Is_Schengen__c = true,
      Flag_URL__c = 'https://flags.restcountries.com/v5/w320/' +
        ISO2[i].toLowerCase() +
        '.png',
      Last_Synced__c = Datetime.now().addDays(-i),
      Source_Status__c = 'Synced'
    )
  );
}
upsert countries Country_Profile__c.ISO2__c;
System.debug('Countries: ' + countries.size());

// --- Airports (10 per country = 50) ---
List<Airport__c> airports = new List<Airport__c>();
for (Integer c = 0; c < PARENTS; c++) {
  for (Integer a = 0; a < CHILDREN; a++) {
    Integer idx = c * CHILDREN + a;
    String iata = 'T' + String.valueOf(idx).leftPad(2, '0');
    airports.add(
      new Airport__c(
        Name = COUNTRY_NAMES[c] + ' Airport ' + (a + 1),
        IATA__c = iata,
        City__c = COUNTRY_NAMES[c] + ' City ' + (a + 1),
        Country__c = countries[c].Id,
        External_Id__c = 'mock-airport-' + iata + '-' + RUN,
        Latitude__c = 55.0 + (idx * 0.11),
        Longitude__c = 5.0 + (idx * 0.17),
        Terminals__c = 'T1,T2,T3',
        Timezone__c = TIMEZONES[c]
      )
    );
  }
}
insert airports;
System.debug('Airports: ' + airports.size());

// --- Airlines (5) ---
List<Airline__c> airlines = new List<Airline__c>();
for (Integer i = 0; i < PARENTS; i++) {
  airlines.add(
    new Airline__c(
      Name = AIRLINE_NAMES[i],
      Code__c = AIRLINE_CODES[i],
      Alliance__c = ALLIANCES[i],
      External_Id__c = String.valueOf(9000 + i)
    )
  );
}
insert airlines;
System.debug('Airlines: ' + airlines.size());

// --- Aircraft (10 per airline = 50) ---
List<Aircraft__c> aircraft = new List<Aircraft__c>();
for (Integer al = 0; al < PARENTS; al++) {
  for (Integer ac = 0; ac < CHILDREN; ac++) {
    Integer idx = al * CHILDREN + ac;
    // Home airport: prefer airports of the matching country index
    Airport__c home = airports[al * CHILDREN + Math.mod(ac, CHILDREN)];
    String tail = ('SB' + String.valueOf(idx).leftPad(3, '0')).left(10);
    aircraft.add(
      new Aircraft__c(
        Name = tail,
        Tail_Number__c = tail,
        Airline__c = airlines[al].Id,
        Home_Airport__c = home.Id,
        Model__c = MODELS[Math.mod(ac, MODELS.size())],
        Type_Rating__c = TYPE_RATINGS[Math.mod(ac, TYPE_RATINGS.size())],
        Economy_Seats__c = 72,
        Business_Seats__c = 18,
        First_Class_Seats__c = 8,
        Status__c = ac == 9 ? 'Maintenance' : 'Active'
      )
    );
  }
}
insert aircraft;
System.debug('Aircraft: ' + aircraft.size());

// --- Flights (5 published parents for crew + tickets) ---
List<Flight__c> flights = new List<Flight__c>();
for (Integer i = 0; i < PARENTS; i++) {
  Airport__c origin = airports[i * CHILDREN];
  Airport__c dest = airports[Math.mod(i + 1, PARENTS) * CHILDREN];
  Aircraft__c plane = aircraft[i * CHILDREN];
  Datetime dep = Datetime.now().addDays(i + 2).addHours(8);
  flights.add(
    new Flight__c(
      Flight_Number__c = AIRLINE_CODES[i] + String.valueOf(100 + i),
      Airline__c = airlines[i].Id,
      Aircraft__c = plane.Id,
      Origin_Airport__c = origin.Id,
      Destination_Airport__c = dest.Id,
      Scheduled_Departure__c = dep,
      Scheduled_Arrival__c = dep.addHours(3),
      Status__c = 'Scheduled',
      // Published exercises FlightTriggerHandler aircraft assignment path on
      // rows that omit Aircraft__c; we set Aircraft explicitly so relations
      // are complete and the trigger is a no-op assign.
      Publish_Status__c = 'Published',
      Seats_Total__c = 98,
      Seats_Available__c = 88,
      Base_Fare__c = 199 + (i * 40),
      Gate__c = 'G' + String.valueOf(i + 1),
      Terminal__c = 'T' + String.valueOf(Math.mod(i, 3) + 1),
      External_Id__c = 'mock-flight-' + AIRLINE_CODES[i] + '-' + RUN
    )
  );
}
insert flights;
System.debug('Flights: ' + flights.size());

// --- Crew members (50) + assignments (10 per flight) ---
List<Crew_Member__c> crew = new List<Crew_Member__c>();
for (Integer i = 0; i < PARENTS * CHILDREN; i++) {
  Integer countryIdx = Math.mod(i, PARENTS);
  Integer roleIdx = Math.mod(i, CREW_ROLES.size());
  String rating = TYPE_RATINGS[Math.mod(i, TYPE_RATINGS.size())];
  crew.add(
    new Crew_Member__c(
      Name = FIRST_NAMES[Math.mod(i, FIRST_NAMES.size())] +
        ' ' +
        LAST_NAMES[Math.mod(i, LAST_NAMES.size())] +
        ' ' +
        String.valueOf(i),
      Role__c = CREW_ROLES[roleIdx],
      Status__c = Math.mod(i, 17) == 0 ? 'On Leave' : 'Active',
      Base_Airport__c = airports[i].Id,
      License_Number__c = 'LIC-' +
        RUN +
        '-' +
        String.valueOf(i).leftPad(3, '0'),
      Medical_Expiry__c = Date.today().addMonths(6 + Math.mod(i, 12)),
      Type_Ratings__c = rating +
        (Math.mod(i, 2) == 0
          ? ';' + TYPE_RATINGS[Math.mod(i + 1, TYPE_RATINGS.size())]
          : ''),
      User__c = runningUserId
    )
  );
}
insert crew;
System.debug('Crew members: ' + crew.size());

List<Crew_Assignment__c> assignments = new List<Crew_Assignment__c>();
for (Integer f = 0; f < PARENTS; f++) {
  Flight__c flight = flights[f];
  for (Integer a = 0; a < CHILDREN; a++) {
    Integer crewIdx = f * CHILDREN + a;
    assignments.add(
      new Crew_Assignment__c(
        Flight__c = flight.Id,
        Crew_Member__c = crew[crewIdx].Id,
        Role__c = CREW_ROLES[a],
        Duty_Start__c = flight.Scheduled_Departure__c.addHours(-2),
        Duty_End__c = flight.Scheduled_Arrival__c.addHours(1)
      )
    );
  }
}
insert assignments;
System.debug('Crew assignments: ' + assignments.size());

// --- Contacts for bookers / passengers ---
Account mockAccount = new Account(Name = 'SkyBridge Mock Bookers ' + RUN);
insert mockAccount;

List<Contact> bookers = new List<Contact>();
for (Integer i = 0; i < PARENTS; i++) {
  bookers.add(
    new Contact(
      AccountId = mockAccount.Id,
      FirstName = 'Booker',
      LastName = LAST_NAMES[i],
      Email = 'booker' + i + '.' + RUN + '@example.com'
    )
  );
}
insert bookers;

List<Contact> passengers = new List<Contact>();
for (Integer i = 0; i < PARENTS * CHILDREN; i++) {
  passengers.add(
    new Contact(
      AccountId = mockAccount.Id,
      FirstName = FIRST_NAMES[Math.mod(i, FIRST_NAMES.size())],
      LastName = LAST_NAMES[Math.mod(i, LAST_NAMES.size())] + i,
      Email = 'pax' + i + '.' + RUN + '@example.com'
    )
  );
}
insert passengers;

// --- Bookings (5) + Tickets (10 per booking) ---
List<Booking__c> bookings = new List<Booking__c>();
for (Integer i = 0; i < PARENTS; i++) {
  bookings.add(
    new Booking__c(
      Booker__c = bookers[i].Id,
      Source__c = BOOKING_SOURCES[i],
      Status__c = BOOKING_STATUSES[i],
      Idempotency_Key__c = 'mock-book-' + RUN + '-' + i,
      Modification_Idempotency_Key__c = 'mock-mod-' + RUN + '-' + i,
      Pending_Modification__c = i == 1 ? 'SeatChange' : 'None'
    )
  );
}
insert bookings;
System.debug('Bookings: ' + bookings.size());

List<Ticket__c> tickets = new List<Ticket__c>();
for (Integer b = 0; b < PARENTS; b++) {
  Flight__c flight = flights[b];
  String cabin = CABINS[Math.mod(b, CABINS.size())];
  Decimal fare = flight.Base_Fare__c;
  if (cabin == 'Business') {
    fare = fare * 2;
  } else if (cabin == 'First') {
    fare = fare * 3;
  }
  for (Integer t = 0; t < CHILDREN; t++) {
    Integer paxIdx = b * CHILDREN + t;
    Integer row = 1 + t;
    String seat =
      String.valueOf(row) +
      (new List<String>{ 'A', 'B', 'C', 'D', 'E', 'F' })[Math.mod(t, 6)];
    tickets.add(
      new Ticket__c(
        Booking__c = bookings[b].Id,
        Flight__c = flight.Id,
        Passenger__c = passengers[paxIdx].Id,
        Passenger_First_Name__c = passengers[paxIdx].FirstName,
        Passenger_Last_Name__c = passengers[paxIdx].LastName,
        Cabin__c = cabin,
        Seat__c = seat.left(5),
        Flight_Seat_Key__c = String.valueOf(flight.Id) + '|' + seat,
        Fare__c = fare,
        Bags__c = Math.mod(t, 3),
        Locator__c = ('M' +
          RUN.left(2) +
          String.valueOf(paxIdx).leftPad(3, '0'))
          .left(6),
        Status__c = bookings[b].Status__c == 'Confirmed'
          ? 'Confirmed'
          : (bookings[b].Status__c == 'Draft' ? 'Pending' : 'Pending'),
        External_Id__c = 'mock-tkt-' + RUN + '-' + paxIdx,
        Special_Requests__c = t == 0
          ? 'Window seat preferred'
          : 'Standard meal',
        Previous_Cabin__c = cabin == 'Economy' ? 'Economy' : 'Economy',
        Previous_Seat__c = seat
      )
    );
  }
}
insert tickets;
System.debug('Tickets: ' + tickets.size());

// Recompute Seats_Available after ticket allocation (10 seats taken per flight)
List<Flight__c> flightSeatUpdates = new List<Flight__c>();
for (Flight__c flight : flights) {
  flightSeatUpdates.add(
    new Flight__c(
      Id = flight.Id,
      Seats_Available__c = flight.Seats_Total__c - CHILDREN
    )
  );
}
update flightSeatUpdates;

// --- Integration logs (related to bookings; fill every field) ---
List<Integration_Log__c> logs = new List<Integration_Log__c>();
List<String> directions = new List<String>{ 'Outbound', 'Inbound' };
List<String> patterns = new List<String>{
  'RequestReply',
  'Saga',
  'FireAndForget',
  'Batch',
  'Virtualization'
};
List<String> logStatuses = new List<String>{
  'Success',
  'Failed',
  'Pending',
  'DeadLetter',
  'Success'
};
for (Integer i = 0; i < PARENTS * 2; i++) {
  Integer b = Math.mod(i, PARENTS);
  Boolean failed = logStatuses[Math.mod(i, logStatuses.size())] != 'Success';
  logs.add(
    new Integration_Log__c(
      Direction__c = directions[Math.mod(i, directions.size())],
      Status__c = logStatuses[Math.mod(i, logStatuses.size())],
      Pattern__c = patterns[Math.mod(i, patterns.size())],
      Operation__c = Math.mod(i, 2) == 0 ? 'CreateBooking' : 'CreateFlight',
      Endpoint__c = 'https://sondahub.example/soap/flights',
      Correlation_Id__c = 'corr-' + RUN + '-' + i,
      Related_Booking__c = bookings[b].Id,
      Occurred_At__c = Datetime.now().addMinutes(-i * 3),
      Http_Status__c = failed ? 500 : 200,
      Fault_Code__c = failed ? 'SOAP-FAULT-' + i : 'NONE',
      Retry_Count__c = failed ? Math.mod(i, 3) : 0,
      Request_Payload__c = '{"bookingId":"' + bookings[b].Id + '","op":"mock"}',
      Response_Payload__c = failed
        ? '{"error":"mock failure"}'
        : '{"ok":true,"locator":"ABC123"}'
    )
  );
}
insert logs;
System.debug('Integration logs: ' + logs.size());

// --- Integration session ---
insert new Integration_Session__c(
  Provider__c = 'SondaHub',
  Sonda_Token__c = 'mock-sonda-token-' + RUN,
  Version__c = 1,
  Locked_Until__c = Datetime.now().addMinutes(5)
);
System.debug('Integration session: 1');

// --- Integration quotas (both providers × recent months) ---
List<Integration_Quota__c> quotas = new List<Integration_Quota__c>();
List<String> providers = new List<String>{ 'RestCountries', 'SondaHub' };
Date monthCursor = Date.today().toStartOfMonth();
for (Integer m = 0; m < PARENTS; m++) {
  Date monthDate = monthCursor.addMonths(-m);
  String monthKey = Datetime.newInstance(
      monthDate,
      Time.newInstance(0, 0, 0, 0)
    )
    .format('yyyy-MM');
  for (String provider : providers) {
    quotas.add(
      new Integration_Quota__c(
        Provider__c = provider,
        Month__c = monthKey,
        Calls_Limit__c = provider == 'RestCountries' ? 1000 : 5000,
        Calls_Used__c = 10 + m * 7
      )
    );
  }
}
insert quotas;
System.debug('Integration quotas: ' + quotas.size());

System.debug(
  'addTestData complete. run=' +
    RUN +
    ' countries=' +
    countries.size() +
    ' airports=' +
    airports.size() +
    ' airlines=' +
    airlines.size() +
    ' aircraft=' +
    aircraft.size() +
    ' flights=' +
    flights.size() +
    ' crew=' +
    crew.size() +
    ' assignments=' +
    assignments.size() +
    ' bookings=' +
    bookings.size() +
    ' tickets=' +
    tickets.size() +
    ' logs=' +
    logs.size() +
    ' quotas=' +
    quotas.size()
);
