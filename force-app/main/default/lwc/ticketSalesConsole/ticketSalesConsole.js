import { LightningElement, api, track } from "lwc";
import { NavigationMixin } from "lightning/navigation";
import searchFlights from "@salesforce/apex/BookingController.searchFlights";
import createBooking from "@salesforce/apex/BookingController.createBooking";
import getBookingStatus from "@salesforce/apex/BookingController.getBookingStatus";
import getBookingStatusByIdempotencyKey from "@salesforce/apex/BookingController.getBookingStatusByIdempotencyKey";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import {
  subscribe,
  unsubscribe,
  onError,
  isEmpEnabled,
} from "lightning/empApi";

const STEPS = {
  ROUTE: "route",
  FLIGHT: "flight",
  DETAILS: "details",
  REVIEW: "review",
  STATUS: "status",
};

const CABIN_MULTIPLIERS = {
  Economy: 1.0,
  Business: 1.8,
  First: 2.5,
};

const FLIGHT_COLUMNS = [
  {
    label: "Flight",
    fieldName: "flightNumber",
    type: "text",
  },
  {
    label: "Departure",
    fieldName: "scheduledDepartureLabel",
    type: "text",
  },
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

const TERMINAL_STATUSES = new Set([
  "Confirmed",
  "Failed",
  "Partially Failed",
  "Cancelled",
]);
const MAX_PASSENGERS = 9;
const CHANNEL_CONFIRMED = "/event/Booking_Confirmed__e";
const CHANNEL_FAILED = "/event/Booking_Failed__e";

/**
 * Shared ticket-sales wizard for Agent (FSM) and Portal (Experience).
 * Seats are server-assigned; Contact lookup and seat map are backlog items.
 * Portal refreshes status manually (LWR has no empApi). Agent subscribes to
 * Booking_Confirmed__e / Booking_Failed__e when empApi is available.
 */
export default class TicketSalesConsole extends NavigationMixin(
  LightningElement
) {
  @api title = "Ticket Sales";
  @api bookingSource = "Agent";

  step = STEPS.ROUTE;
  @track flightRows = [];
  @track passengers = [{ id: "p0", firstName: "", lastName: "" }];

  selectedFlight;
  cabin = "Economy";
  bags = 0;
  bookingStatus;
  bookingRecordUrl;
  idempotencyKey;

  isSearching = false;
  isSubmitting = false;
  isRefreshing = false;
  awaitingConfirmation = false;
  errorMessage;
  statusBookingId;
  statusIdempotencyKey;

  confirmedSubscription;
  failedSubscription;

  get columns() {
    return FLIGHT_COLUMNS;
  }

  get cabinOptions() {
    return Object.keys(CABIN_MULTIPLIERS).map((value) => ({
      label: value,
      value,
    }));
  }

  get isRouteStep() {
    return this.step === STEPS.ROUTE;
  }

  get isFlightStep() {
    return this.step === STEPS.FLIGHT;
  }

  get isDetailsStep() {
    return this.step === STEPS.DETAILS;
  }

  get isReviewStep() {
    return this.step === STEPS.REVIEW;
  }

  get isStatusStep() {
    return this.step === STEPS.STATUS;
  }

  get hasFlights() {
    return this.flightRows.length > 0;
  }

  get canAddPassenger() {
    return this.passengers.length < MAX_PASSENGERS;
  }

  get isAddPassengerDisabled() {
    return !this.canAddPassenger;
  }

  get isSinglePassenger() {
    return this.passengers.length === 1;
  }

  get farePerTicket() {
    const base = Number(this.selectedFlight?.baseFare) || 0;
    return base * (CABIN_MULTIPLIERS[this.cabin] || 1);
  }

  get estimatedTotal() {
    return this.farePerTicket * this.passengers.length;
  }

  get estimatedTotalLabel() {
    return this.formatCurrency(this.estimatedTotal);
  }

  get farePerTicketLabel() {
    return this.formatCurrency(this.farePerTicket);
  }

  get selectedFlightLabel() {
    if (!this.selectedFlight) {
      return "";
    }
    return `${this.selectedFlight.flightNumber} · ${this.selectedFlight.scheduledDepartureLabel}`;
  }

  get isConfirmDisabled() {
    return this.isSubmitting || !this.passengersValid();
  }

  get hasFailureReason() {
    return Boolean(this.bookingStatus?.failureReason);
  }

  get showUnsyncedNotice() {
    return (
      this.bookingStatus != null &&
      this.bookingStatus.syncedWithRemote === false &&
      !this.hasFailureReason
    );
  }

  get hasBookingRecordUrl() {
    return Boolean(this.bookingRecordUrl);
  }

  get showRefreshStatus() {
    return this.awaitingConfirmation || this.isRefreshing;
  }

  get isRefreshDisabled() {
    return this.isRefreshing || !this.canRefreshStatus();
  }

  get stepLabel() {
    switch (this.step) {
      case STEPS.ROUTE:
        return "1 · Choose route";
      case STEPS.FLIGHT:
        return "2 · Pick a flight";
      case STEPS.DETAILS:
        return "3 · Cabin & passengers";
      case STEPS.REVIEW:
        return "4 · Review";
      case STEPS.STATUS:
        return "5 · Confirmation";
      default:
        return "";
    }
  }

  get isAgentSource() {
    return (this.bookingSource || "Agent") === "Agent";
  }

  disconnectedCallback() {
    this.teardownOutcomeSubscriptions();
  }

  async handleLocationsChange(event) {
    const { origin, destination } = event.detail;
    this.errorMessage = undefined;
    this.selectedFlight = undefined;
    this.bookingStatus = undefined;
    this.flightRows = [];
    this.teardownOutcomeSubscriptions();
    this.awaitingConfirmation = false;
    this.isSearching = true;
    this.step = STEPS.ROUTE;
    try {
      const flights = await searchFlights({
        originIso2: origin.iso2Code,
        destinationIso2: destination.iso2Code,
      });
      this.flightRows = (flights || []).map((flight) => ({
        ...flight,
        id: flight.recordId,
        scheduledDepartureLabel: this.formatDeparture(
          flight.scheduledDeparture
        ),
      }));
      this.step = STEPS.FLIGHT;
    } catch (error) {
      this.errorMessage = this.reduceError(error);
    } finally {
      this.isSearching = false;
    }
  }

  handleFlightRowSelection(event) {
    const selectedRows = event.detail.selectedRows || [];
    this.selectedFlight = selectedRows[0];
    this.errorMessage = undefined;
  }

  handleContinueToDetails() {
    if (!this.selectedFlight?.recordId) {
      this.errorMessage = "Select a flight to continue.";
      return;
    }
    this.errorMessage = undefined;
    this.step = STEPS.DETAILS;
  }

  handleCabinChange(event) {
    this.cabin = event.detail.value;
  }

  handleBagsChange(event) {
    this.bags = Number(event.target.value) || 0;
  }

  handlePassengerChange(event) {
    const index = Number(event.target.dataset.index);
    const field = event.target.dataset.field;
    const value = event.target.value;
    this.passengers = this.passengers.map((passenger, i) => {
      return i === index ? { ...passenger, [field]: value } : passenger;
    });
  }

  handleAddPassenger() {
    if (!this.canAddPassenger) {
      return;
    }
    this.passengers = [
      ...this.passengers,
      {
        id: `p${this.passengers.length}-${Date.now()}`,
        firstName: "",
        lastName: "",
      },
    ];
  }

  handleRemovePassenger(event) {
    const index = Number(event.target.dataset.index);
    if (this.passengers.length <= 1) {
      return;
    }
    this.passengers = this.passengers.filter((_, i) => i !== index);
  }

  handleBackToFlights() {
    this.step = STEPS.FLIGHT;
    this.errorMessage = undefined;
  }

  handleContinueToReview() {
    if (!this.passengersValid()) {
      this.errorMessage =
        "Every passenger needs a first and last name (1–9 passengers).";
      return;
    }
    if (this.bags < 0) {
      this.errorMessage = "Bags cannot be negative.";
      return;
    }
    this.errorMessage = undefined;
    this.step = STEPS.REVIEW;
  }

  handleBackToDetails() {
    this.step = STEPS.DETAILS;
    this.errorMessage = undefined;
  }

  async handleConfirm() {
    if (!this.passengersValid() || !this.selectedFlight?.recordId) {
      return;
    }
    this.isSubmitting = true;
    this.errorMessage = undefined;
    this.idempotencyKey = this.newIdempotencyKey();
    try {
      const status = await createBooking({
        request: {
          flightId: this.selectedFlight.recordId,
          cabin: this.cabin,
          bags: this.bags,
          passengers: this.passengers.map((p) => ({
            firstName: p.firstName.trim(),
            lastName: p.lastName.trim(),
          })),
          idempotencyKey: this.idempotencyKey,
        },
        source: this.bookingSource || "Agent",
      });
      await this.applyBookingStatus(status);
      this.step = STEPS.STATUS;
      this.dispatchEvent(
        new ShowToastEvent({
          title: "Booking submitted",
          message: status.bookingNumber
            ? `Booking ${status.bookingNumber} is ${status.status}.`
            : "Booking accepted — confirming seats…",
          variant: "success",
        })
      );
      if (!TERMINAL_STATUSES.has(status.status)) {
        this.beginAwaitingConfirmation(status.bookingId, this.idempotencyKey);
      } else {
        this.awaitingConfirmation = false;
      }
    } catch (error) {
      this.errorMessage = this.reduceError(error);
    } finally {
      this.isSubmitting = false;
    }
  }

  handleStartOver() {
    this.teardownOutcomeSubscriptions();
    this.awaitingConfirmation = false;
    this.isRefreshing = false;
    this.statusBookingId = undefined;
    this.statusIdempotencyKey = undefined;
    this.step = STEPS.ROUTE;
    this.flightRows = [];
    this.selectedFlight = undefined;
    this.cabin = "Economy";
    this.bags = 0;
    this.passengers = [{ id: "p0", firstName: "", lastName: "" }];
    this.bookingStatus = undefined;
    this.bookingRecordUrl = undefined;
    this.idempotencyKey = undefined;
    this.errorMessage = undefined;
  }

  handleRefreshStatus() {
    this.refreshStatus();
  }

  beginAwaitingConfirmation(bookingId, idempotencyKey) {
    this.awaitingConfirmation = true;
    this.statusBookingId = this.asSalesforceId(bookingId);
    this.statusIdempotencyKey = idempotencyKey || this.idempotencyKey;
    if (this.isAgentSource) {
      this.subscribeToOutcomeEvents();
    }
  }

  async refreshStatus() {
    if (this.isRefreshing || !this.canRefreshStatus()) {
      return;
    }
    this.isRefreshing = true;
    this.errorMessage = undefined;
    try {
      const bookingId = this.asSalesforceId(this.statusBookingId);
      const status = bookingId
        ? await getBookingStatus({ bookingId })
        : await getBookingStatusByIdempotencyKey({
            idempotencyKey: this.statusIdempotencyKey,
          });
      await this.applyBookingStatus(status);
      const resolvedId = this.asSalesforceId(status?.bookingId);
      if (resolvedId) {
        this.statusBookingId = resolvedId;
      }
      if (TERMINAL_STATUSES.has(status.status)) {
        this.awaitingConfirmation = false;
        this.teardownOutcomeSubscriptions();
      }
    } catch (error) {
      this.errorMessage = this.reduceError(error);
    } finally {
      this.isRefreshing = false;
    }
  }

  canRefreshStatus() {
    return Boolean(
      this.asSalesforceId(this.statusBookingId) || this.statusIdempotencyKey
    );
  }

  /**
   * Agent Lightning Experience only (gated by bookingSource + isEmpEnabled).
   * LWR Experience does not support empApi — Portal relies on Refresh status.
   * Outcome PEs come from confirmation/intake queueables, not BookingController.
   */
  async subscribeToOutcomeEvents() {
    this.teardownOutcomeSubscriptions();
    try {
      const enabled = await isEmpEnabled();
      if (!enabled) {
        return;
      }
      onError(() => {
        // Streaming errors: Refresh status remains available.
      });
      const onMessage = (message) => {
        this.handleOutcomeEvent(message);
      };
      this.confirmedSubscription = await subscribe(
        CHANNEL_CONFIRMED,
        -1,
        onMessage
      );
      this.failedSubscription = await subscribe(CHANNEL_FAILED, -1, onMessage);
    } catch {
      // empApi unavailable in this context — Refresh button still works.
    }
  }

  handleOutcomeEvent(message) {
    const payload = message?.data?.payload;
    if (!payload || !this.awaitingConfirmation) {
      return;
    }
    const key = this.statusIdempotencyKey || this.idempotencyKey;
    const eventKey = payload.Idempotency_Key__c;
    const eventBookingId = this.asSalesforceId(payload.Booking_Id__c);
    const keyMatch = key && eventKey && eventKey === key;
    const idMatch =
      eventBookingId &&
      this.statusBookingId &&
      eventBookingId === this.statusBookingId;
    if (!keyMatch && !idMatch) {
      return;
    }
    if (eventBookingId) {
      this.statusBookingId = eventBookingId;
    }
    this.refreshStatus();
  }

  teardownOutcomeSubscriptions() {
    if (this.confirmedSubscription) {
      unsubscribe(this.confirmedSubscription, () => {});
    }
    if (this.failedSubscription) {
      unsubscribe(this.failedSubscription, () => {});
    }
    this.confirmedSubscription = undefined;
    this.failedSubscription = undefined;
  }

  /**
   * Apex may omit bookingId or serialize it as null; reject anything that is
   * not an 15/18-char Salesforce Id so status calls never hit getBookingStatus
   * with a null argument.
   */
  asSalesforceId(value) {
    if (value == null) {
      return undefined;
    }
    const id = String(value).trim();
    return /^[a-zA-Z0-9]{15}([a-zA-Z0-9]{3})?$/.test(id) ? id : undefined;
  }

  async applyBookingStatus(status) {
    this.bookingStatus = status;
    this.bookingRecordUrl = undefined;
    if (!status?.bookingId) {
      return;
    }
    this.bookingRecordUrl = await this[NavigationMixin.GenerateUrl]({
      type: "standard__recordPage",
      attributes: {
        recordId: status.bookingId,
        objectApiName: "Booking__c",
        actionName: "view",
      },
    });
  }

  passengersValid() {
    if (!this.passengers.length || this.passengers.length > MAX_PASSENGERS) {
      return false;
    }
    return this.passengers.every(
      (p) => p.firstName?.trim() && p.lastName?.trim()
    );
  }

  newIdempotencyKey() {
    if (typeof crypto !== "undefined" && crypto.randomUUID) {
      return crypto.randomUUID();
    }
    return `lwc-${Date.now()}-${Math.random().toString(16).slice(2)}`;
  }

  formatDeparture(value) {
    if (!value) {
      return "";
    }
    const date = new Date(value);
    return Number.isNaN(date.getTime()) ? value : date.toLocaleString();
  }

  formatCurrency(amount) {
    return new Intl.NumberFormat(undefined, {
      style: "currency",
      currency: "USD",
    }).format(amount || 0);
  }

  reduceError(error) {
    if (Array.isArray(error?.body)) {
      return error.body.map((e) => e.message).join(", ");
    }
    return error?.body?.message || error?.message || "Unknown error";
  }
}
