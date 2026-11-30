import { createElement } from "lwc";
import TicketSalesConsole from "c/ticketSalesConsole";
import searchFlights from "@salesforce/apex/BookingController.searchFlights";
import createBooking from "@salesforce/apex/BookingController.createBooking";
import getBookingStatus from "@salesforce/apex/BookingController.getBookingStatus";
import getBookingStatusByIdempotencyKey from "@salesforce/apex/BookingController.getBookingStatusByIdempotencyKey";

jest.mock(
  "@salesforce/apex/BookingController.searchFlights",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/BookingController.createBooking",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/BookingController.getBookingStatus",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/BookingController.getBookingStatusByIdempotencyKey",
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  "lightning/empApi",
  () => ({
    subscribe: jest.fn(() => Promise.resolve({})),
    unsubscribe: jest.fn(),
    onError: jest.fn(),
    isEmpEnabled: jest.fn(() => Promise.resolve(false)),
  }),
  { virtual: true }
);

/* eslint-disable @lwc/lwc/no-async-operation -- flushPromises helper */
const flushPromises = () => new Promise((resolve) => setTimeout(resolve, 0));

const FLIGHTS = [
  {
    recordId: "a0X000000000001AAA",
    flightNumber: "SB1001",
    scheduledDeparture: "2026-12-15T10:00:00.000Z",
    seatsAvailable: 40,
    baseFare: 299,
  },
];

const BOOKING = {
  bookingId: "a0Y000000000001AAA",
  bookingNumber: "BK-0001",
  status: "Pending",
  source: "Agent",
  totalFare: 299,
  tickets: [
    {
      ticketId: "a0Z000000000001AAA",
      seat: "1A",
      cabin: "Economy",
    },
  ],
};

function createComponent(props = {}) {
  const element = createElement("c-ticket-sales-console", {
    is: TicketSalesConsole,
  });
  Object.assign(element, props);
  document.body.appendChild(element);
  return element;
}

async function searchRoute(element) {
  searchFlights.mockResolvedValue(FLIGHTS);
  element.shadowRoot.querySelector("c-flight-location-picker").dispatchEvent(
    new CustomEvent("locationschange", {
      detail: {
        origin: { iso2Code: "AR", name: "Argentina" },
        destination: { iso2Code: "CA", name: "Canada" },
      },
      bubbles: true,
    })
  );
  await flushPromises();
}

function clickButton(element, label) {
  const button = [
    ...element.shadowRoot.querySelectorAll("lightning-button"),
  ].find((candidate) => candidate.label === label);
  button.click();
}

function setPassengerNames(element, firstName, lastName) {
  const inputs = [...element.shadowRoot.querySelectorAll("lightning-input")];
  for (const input of inputs) {
    if (input.dataset.field === "firstName") {
      input.value = firstName;
      input.dispatchEvent(new CustomEvent("change"));
    }
    if (input.dataset.field === "lastName") {
      input.value = lastName;
      input.dispatchEvent(new CustomEvent("change"));
    }
  }
}

describe("c-ticket-sales-console", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("searches and lists bookable flights", async () => {
    const element = createComponent();
    await searchRoute(element);

    expect(searchFlights).toHaveBeenCalledWith({
      originIso2: "AR",
      destinationIso2: "CA",
    });
    expect(
      element.shadowRoot.querySelector("lightning-datatable")
    ).not.toBeNull();
  });

  it("shows Apex search errors", async () => {
    const element = createComponent();
    searchFlights.mockRejectedValue({ body: { message: "No airports" } });
    element.shadowRoot.querySelector("c-flight-location-picker").dispatchEvent(
      new CustomEvent("locationschange", {
        detail: {
          origin: { iso2Code: "AR", name: "Argentina" },
          destination: { iso2Code: "XX", name: "Nowhere" },
        },
        bubbles: true,
      })
    );
    await flushPromises();

    expect(element.shadowRoot.textContent).toContain("No airports");
  });

  it("confirms a booking after flight and passenger steps", async () => {
    const element = createComponent({ bookingSource: "Agent" });
    await searchRoute(element);

    element.shadowRoot.querySelector("lightning-datatable").dispatchEvent(
      new CustomEvent("rowselection", {
        detail: {
          selectedRows: [
            {
              ...FLIGHTS[0],
              id: FLIGHTS[0].recordId,
              scheduledDepartureLabel: "Dec 15",
            },
          ],
        },
      })
    );
    await flushPromises();
    clickButton(element, "Continue");
    await flushPromises();

    setPassengerNames(element, "Ada", "Lovelace");
    await flushPromises();
    clickButton(element, "Review");
    await flushPromises();

    // Terminal status skips awaitingConfirmation / empApi subscribe in Jest.
    createBooking.mockResolvedValue({
      ...BOOKING,
      status: "Confirmed",
    });
    clickButton(element, "Confirm booking");
    await flushPromises();
    await flushPromises();

    expect(createBooking).toHaveBeenCalled();
    const args = createBooking.mock.calls[0][0];
    expect(args.source).toBe("Agent");
    expect(args.request.flightId).toBe(FLIGHTS[0].recordId);
    expect(args.request.passengers[0]).toEqual({
      firstName: "Ada",
      lastName: "Lovelace",
    });
    expect(getBookingStatus).not.toHaveBeenCalled();
    expect(element.shadowRoot.textContent).toContain("BK-0001");
    const bookingLink = element.shadowRoot.querySelector("a");
    expect(bookingLink).not.toBeNull();
    expect(bookingLink.href).toContain("example.com");
    expect(bookingLink.textContent).toBe("BK-0001");
  });

  it("Portal refresh loads status by idempotency key", async () => {
    const element = createComponent({ bookingSource: "Portal" });
    await searchRoute(element);

    element.shadowRoot.querySelector("lightning-datatable").dispatchEvent(
      new CustomEvent("rowselection", {
        detail: {
          selectedRows: [
            {
              ...FLIGHTS[0],
              id: FLIGHTS[0].recordId,
              scheduledDepartureLabel: "Dec 15",
            },
          ],
        },
      })
    );
    await flushPromises();
    clickButton(element, "Continue");
    await flushPromises();

    setPassengerNames(element, "Carl", "Johnson");
    await flushPromises();
    clickButton(element, "Review");
    await flushPromises();

    createBooking.mockResolvedValue({
      status: "Pending",
      source: "Portal",
      flightId: FLIGHTS[0].recordId,
      totalFare: 299,
      tickets: [],
    });
    getBookingStatusByIdempotencyKey.mockResolvedValue({
      ...BOOKING,
      status: "Confirmed",
    });

    clickButton(element, "Confirm booking");
    await flushPromises();
    await flushPromises();

    expect(getBookingStatus).not.toHaveBeenCalled();
    expect(getBookingStatusByIdempotencyKey).not.toHaveBeenCalled();
    expect(element.shadowRoot.textContent).toContain("confirming");
    clickButton(element, "Refresh status");
    await flushPromises();
    await flushPromises();

    expect(getBookingStatusByIdempotencyKey).toHaveBeenCalled();
    expect(
      getBookingStatusByIdempotencyKey.mock.calls[0][0].idempotencyKey
    ).toBeTruthy();
    expect(element.shadowRoot.textContent).toContain("BK-0001");
  });

  it("shows failure reason on a failed booking", async () => {
    const element = createComponent({ bookingSource: "Agent" });
    await searchRoute(element);

    element.shadowRoot.querySelector("lightning-datatable").dispatchEvent(
      new CustomEvent("rowselection", {
        detail: {
          selectedRows: [
            {
              ...FLIGHTS[0],
              id: FLIGHTS[0].recordId,
              scheduledDepartureLabel: "Dec 15",
            },
          ],
        },
      })
    );
    await flushPromises();
    clickButton(element, "Continue");
    await flushPromises();

    setPassengerNames(element, "Ada", "Lovelace");
    await flushPromises();
    clickButton(element, "Review");
    await flushPromises();

    createBooking.mockResolvedValue({
      ...BOOKING,
      status: "Failed",
      failureReason: "SondaHub is down",
    });
    clickButton(element, "Confirm booking");
    await flushPromises();
    await flushPromises();

    expect(element.shadowRoot.textContent).toContain("SondaHub is down");
  });

  it("blocks continue without a selected flight", async () => {
    const element = createComponent();
    await searchRoute(element);
    clickButton(element, "Continue");
    await flushPromises();
    expect(element.shadowRoot.textContent).toContain(
      "Select a flight to continue."
    );
  });
});
