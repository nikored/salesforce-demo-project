import { LightningElement, api } from "lwc";
import checkFlights from "@salesforce/apex/SchedulingController.checkFlights";
import scheduleFlight from "@salesforce/apex/SchedulingController.scheduleFlight";
import getFlightPublishStatus from "@salesforce/apex/SchedulingController.getFlightPublishStatus";
import { ShowToastEvent } from "lightning/platformShowToastEvent";

const FLIGHT_COLUMNS = [
  {
    label: "Flight",
    fieldName: "flightNumber",
    type: "text",
    sortable: true,
  },
  { label: "Status", fieldName: "status", type: "text" },
  {
    label: "Departure",
    fieldName: "scheduledDepartureLabel",
    type: "text",
  },
  { label: "Gate", fieldName: "gate", type: "text" },
  {
    label: "Seats left",
    fieldName: "seatsAvailable",
    type: "number",
    cellAttributes: { alignment: "right" },
  },
  {
    label: "Base fare",
    fieldName: "baseFare",
    type: "currency",
    cellAttributes: { alignment: "right" },
  },
];

const STATUS_VARIANT = {
  Pending: "warning",
  Published: "success",
  Failed: "error",
};

const DEFAULT_SEATS_TOTAL = 180;

/**
 * Dispatcher-facing flight scheduler: pick an origin/destination country pair,
 * review the flights SondaHub already has on that route (SOAP), then schedule
 * a new flight — a local Flight__c is created as Pending and published to
 * SondaHub asynchronously (Queueable → SOAP CreateFlight).
 */
export default class FlightScheduler extends LightningElement {
  @api title = "Flight Scheduler";

  route;
  airlines = [];
  flightRows = [];
  originAirportIata;
  destinationAirportIata;

  scheduledFlightId;
  publishStatus;

  isChecking = false;
  isScheduling = false;
  errorMessage;

  flightNumber = "";
  airlineId;
  departure;
  baseFare;

  get columns() {
    return FLIGHT_COLUMNS;
  }

  get hasResults() {
    return this.flightRows.length > 0;
  }

  get hasRoute() {
    return !!this.route;
  }

  get hasAirports() {
    return !!(this.originAirportIata && this.destinationAirportIata);
  }

  get airportSummary() {
    return `Route airports: ${this.originAirportIata} → ${this.destinationAirportIata}`;
  }

  get airlineOptions() {
    return this.airlines.map((airline) => ({
      label: airline.name,
      value: String(airline.externalId),
    }));
  }

  get defaultFlightNumber() {
    return `SB${Math.floor(1000 + Math.random() * 9000)}`;
  }

  get isScheduleDisabled() {
    return (
      this.isScheduling ||
      !this.flightNumber.trim() ||
      !this.airlineId ||
      !this.departure ||
      this.baseFare == null
    );
  }

  get hasScheduledFlight() {
    return !!this.scheduledFlightId;
  }

  get scheduledFlightLink() {
    return `/${this.scheduledFlightId}`;
  }

  get publishStatusVariant() {
    return STATUS_VARIANT[this.publishStatus] || "neutral";
  }

  get isPendingPublish() {
    return this.publishStatus === "Pending";
  }

  async handleLocationsChange(event) {
    const { origin, destination } = event.detail;
    this.errorMessage = undefined;
    this.scheduledFlightId = undefined;
    this.publishStatus = undefined;
    this.flightRows = [];
    this.isChecking = true;
    try {
      const result = await checkFlights({
        originIso2: origin.iso2Code,
        destinationIso2: destination.iso2Code,
      });
      this.route = { origin, destination };
      this.airlines = result.airlines || [];
      this.originAirportIata = result.originAirport?.iata;
      this.destinationAirportIata = result.destinationAirport?.iata;
      this.flightRows = (result.flights || []).map((flight) => ({
        ...flight,
        id: flight.externalId || flight.flightNumber,
        scheduledDepartureLabel: this.formatDeparture(
          flight.scheduledDeparture
        ),
      }));
      this.flightNumber = this.defaultFlightNumber;
      this.departure = undefined;
      this.baseFare = undefined;
      if (this.airlines.length > 0) {
        this.airlineId = String(this.airlines[0].externalId);
      }
    } catch (error) {
      this.errorMessage = this.reduceError(error);
      this.route = undefined;
    } finally {
      this.isChecking = false;
    }
  }

  handleFlightNumberChange(event) {
    this.flightNumber = event.target.value;
  }

  handleAirlineChange(event) {
    this.airlineId = event.target.value;
  }

  handleDepartureChange(event) {
    this.departure = event.target.value;
  }

  handleBaseFareChange(event) {
    this.baseFare = event.target.value;
  }

  async handleSchedule() {
    this.isScheduling = true;
    this.errorMessage = undefined;
    try {
      const recordId = await scheduleFlight({
        originIata: this.originAirportIata,
        destinationIata: this.destinationAirportIata,
        flightNumber: this.flightNumber.trim(),
        airlineId: this.airlineId,
        departure: this.departure,
        baseFare: this.baseFare,
        seatsTotal: DEFAULT_SEATS_TOTAL,
      });
      this.scheduledFlightId = recordId;
      this.publishStatus = "Pending";
      this.dispatchEvent(
        new ShowToastEvent({
          title: "Flight scheduled",
          message:
            "The flight was created as Pending and is being published to SondaHub.",
          variant: "success",
        })
      );
      this.refreshPublishStatus();
    } catch (error) {
      this.errorMessage = this.reduceError(error);
    } finally {
      this.isScheduling = false;
    }
  }

  async refreshPublishStatus() {
    if (!this.scheduledFlightId) {
      return;
    }
    try {
      this.publishStatus = await getFlightPublishStatus({
        recordId: this.scheduledFlightId,
      });
    } catch (error) {
      this.errorMessage = this.reduceError(error);
    }
  }

  formatDeparture(value) {
    if (!value) {
      return "";
    }
    const date = new Date(value);
    return Number.isNaN(date.getTime()) ? value : date.toLocaleString();
  }

  reduceError(error) {
    if (Array.isArray(error?.body)) {
      return error.body.map((e) => e.message).join(", ");
    }
    return error?.body?.message || error?.message || "Unknown error";
  }
}
