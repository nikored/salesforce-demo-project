import { createElement } from "lwc";
import FlightScheduler from "c/flightScheduler";
import checkFlights from "@salesforce/apex/SchedulingController.checkFlights";
import scheduleFlight from "@salesforce/apex/SchedulingController.scheduleFlight";
import getFlightPublishStatus from "@salesforce/apex/SchedulingController.getFlightPublishStatus";

jest.mock(
  "@salesforce/apex/SchedulingController.checkFlights",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

jest.mock(
  "@salesforce/apex/SchedulingController.scheduleFlight",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

jest.mock(
  "@salesforce/apex/SchedulingController.getFlightPublishStatus",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const ROUTE = {
  origin: { iso2Code: "AR", name: "Argentina" },
  destination: { iso2Code: "CA", name: "Canada" },
};

const ROUTE_RESULT = {
  originAirport: { iata: "EZE", name: "Ministro Pistarini International" },
  destinationAirport: { iata: "YYZ", name: "Toronto Pearson International" },
  airlines: [{ externalId: 1, code: "SB", name: "SkyBridge Air" }],
  flights: [
    {
      externalId: 101,
      flightNumber: "SB1001",
      status: "scheduled",
      scheduledDeparture: "2026-12-01T10:00:00.000Z",
      gate: "A1",
      seatsAvailable: 42,
      baseFare: 450,
    },
  ],
};

const flushPromises = () => new Promise((resolve) => setTimeout(resolve, 0));

function scheduleButton(element) {
  return [...element.shadowRoot.querySelectorAll("lightning-button")].find(
    (button) => button.label === "Schedule flight"
  );
}

function setInputValue(element, label, value) {
  const input = [
    ...element.shadowRoot.querySelectorAll("lightning-input"),
  ].find((candidate) => candidate.label === label);
  input.value = value;
  input.dispatchEvent(new CustomEvent("change"));
}

function createComponent() {
  const element = createElement("c-flight-scheduler", { is: FlightScheduler });
  document.body.appendChild(element);
  return element;
}

function selectRoute(element, result = ROUTE_RESULT) {
  checkFlights.mockResolvedValue(result);
  element.shadowRoot
    .querySelector("c-flight-location-picker")
    .dispatchEvent(
      new CustomEvent("locationschange", { detail: ROUTE, bubbles: true })
    );
  return flushPromises();
}

describe("c-flight-scheduler", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("hosts the location picker and no table before a route is picked", () => {
    const element = createComponent();
    expect(
      element.shadowRoot.querySelector("c-flight-location-picker")
    ).not.toBeNull();
    expect(element.shadowRoot.querySelector("lightning-datatable")).toBeNull();
    expect(checkFlights).not.toHaveBeenCalled();
  });

  it("checks flights when both countries are picked", async () => {
    const element = createComponent();
    await selectRoute(element);

    expect(checkFlights).toHaveBeenCalledWith({
      originIso2: "AR",
      destinationIso2: "CA",
    });
    const table = element.shadowRoot.querySelector("lightning-datatable");
    expect(table).not.toBeNull();
    expect(table.data.length).toBe(1);
    expect(table.data[0].flightNumber).toBe("SB1001");
    expect(element.shadowRoot.textContent).toContain("EZE → YYZ");
  });

  it("shows the error when the route check fails", async () => {
    checkFlights.mockRejectedValue({ body: { message: "SondaHub is down" } });
    const element = createComponent();
    element.shadowRoot
      .querySelector("c-flight-location-picker")
      .dispatchEvent(
        new CustomEvent("locationschange", { detail: ROUTE, bubbles: true })
      );
    await flushPromises();

    const alert = element.shadowRoot.querySelector('[role="alert"]');
    expect(alert.textContent).toContain("SondaHub is down");
    expect(element.shadowRoot.querySelector("lightning-datatable")).toBeNull();
  });

  it("shows a message when SondaHub has no airports for a country", async () => {
    checkFlights.mockRejectedValue({
      body: { message: "SondaHub has no airports for AR (origin)." },
    });
    const element = createComponent();
    element.shadowRoot
      .querySelector("c-flight-location-picker")
      .dispatchEvent(
        new CustomEvent("locationschange", { detail: ROUTE, bubbles: true })
      );
    await flushPromises();

    const alert = element.shadowRoot.querySelector('[role="alert"]');
    expect(alert.textContent).toContain(
      "SondaHub has no airports for AR (origin)."
    );
  });

  it("shows an empty state and still allows scheduling when the route has no flights", async () => {
    scheduleFlight.mockResolvedValue("a03000000000000AAA");
    getFlightPublishStatus.mockResolvedValue("Published");
    const element = createComponent();
    await selectRoute(element, { ...ROUTE_RESULT, flights: [] });

    expect(element.shadowRoot.querySelector("lightning-datatable")).toBeNull();
    expect(element.shadowRoot.textContent).toContain(
      "No recent flights found"
    );
    expect(element.shadowRoot.textContent).toContain("EZE → YYZ");

    setInputValue(element, "Departure", "2026-12-01T10:00");
    setInputValue(element, "Base fare (USD)", "450");
    scheduleButton(element).click();
    await flushPromises();
    await flushPromises();

    expect(scheduleFlight).toHaveBeenCalledWith(
      expect.objectContaining({
        originIata: "EZE",
        destinationIata: "YYZ",
        airlineId: "1",
      })
    );
  });

  it("schedules a flight and tracks its publish status", async () => {
    scheduleFlight.mockResolvedValue("a03000000000000AAA");
    getFlightPublishStatus.mockResolvedValue("Published");
    const element = createComponent();
    await selectRoute(element);

    setInputValue(element, "Departure", "2026-12-01T10:00");
    setInputValue(element, "Base fare (USD)", "450");
    scheduleButton(element).click();
    await flushPromises();
    await flushPromises();
    await flushPromises();

    expect(scheduleFlight).toHaveBeenCalledWith(
      expect.objectContaining({
        originIata: "EZE",
        destinationIata: "YYZ",
        airlineId: "1",
        departure: "2026-12-01T10:00",
        baseFare: "450",
      })
    );
    const badge = element.shadowRoot.querySelector("lightning-badge");
    expect(badge.label).toBe("Published");
  });

  it("shows the error when scheduling fails", async () => {
    scheduleFlight.mockRejectedValue({
      body: { message: "Flight number already exists" },
    });
    const element = createComponent();
    await selectRoute(element);

    setInputValue(element, "Departure", "2026-12-01T10:00");
    setInputValue(element, "Base fare (USD)", "450");
    scheduleButton(element).click();
    await flushPromises();

    const alert = element.shadowRoot.querySelector('[role="alert"]');
    expect(alert.textContent).toContain("Flight number already exists");
  });
});
