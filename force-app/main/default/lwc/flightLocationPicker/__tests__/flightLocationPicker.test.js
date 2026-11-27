import { createElement } from "lwc";
import FlightLocationPicker from "c/flightLocationPicker";

const CANADA = {
  iso2Code: "CA",
  name: "Canada",
  flagUrl: "https://flags.restcountries.com/v5/w320/ca.png",
};

const ARGENTINA = {
  iso2Code: "AR",
  name: "Argentina",
  flagUrl: "https://flags.restcountries.com/v5/w320/ar.png",
};

function createComponent() {
  const element = createElement("c-flight-location-picker", {
    is: FlightLocationPicker,
  });
  document.body.appendChild(element);
  return element;
}

function explorers(element) {
  return element.shadowRoot.querySelectorAll("c-country-explorer");
}

const flushPromises = () => new Promise((resolve) => setTimeout(resolve, 0));

describe("c-flight-location-picker", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it("renders two lean country explorers", () => {
    const element = createComponent();
    const instances = explorers(element);

    expect(instances.length).toBe(2);
    expect(instances[0].variant).toBe("line");
    expect(instances[1].variant).toBe("line");
  });

  it("fires locationschange once both countries are selected", () => {
    const element = createComponent();
    const handler = jest.fn();
    element.addEventListener("locationschange", handler);
    const [origin, destination] = explorers(element);

    origin.dispatchEvent(new CustomEvent("countryselect", { detail: CANADA }));
    expect(handler).not.toHaveBeenCalled();

    destination.dispatchEvent(
      new CustomEvent("countryselect", { detail: ARGENTINA })
    );

    expect(handler).toHaveBeenCalledTimes(1);
    const { detail } = handler.mock.calls[0][0];
    expect(detail.origin).toEqual(CANADA);
    expect(detail.destination).toEqual(ARGENTINA);
  });

  it("re-fires locationschange when a side changes after completion", () => {
    const element = createComponent();
    const handler = jest.fn();
    element.addEventListener("locationschange", handler);
    const [origin, destination] = explorers(element);

    origin.dispatchEvent(new CustomEvent("countryselect", { detail: CANADA }));
    destination.dispatchEvent(
      new CustomEvent("countryselect", { detail: ARGENTINA })
    );
    origin.dispatchEvent(
      new CustomEvent("countryselect", { detail: ARGENTINA })
    );

    expect(handler).toHaveBeenCalledTimes(2);
    const { detail } = handler.mock.calls[1][0];
    expect(detail.origin.iso2Code).toBe("AR");
    expect(detail.destination.iso2Code).toBe("AR");
  });

  it("swaps origin and destination", () => {
    const element = createComponent();
    const handler = jest.fn();
    element.addEventListener("locationschange", handler);
    const [origin, destination] = explorers(element);

    origin.dispatchEvent(new CustomEvent("countryselect", { detail: CANADA }));
    destination.dispatchEvent(
      new CustomEvent("countryselect", { detail: ARGENTINA })
    );
    expect(handler).toHaveBeenCalledTimes(1);

    element.shadowRoot
      .querySelector("lightning-button-icon")
      .dispatchEvent(new CustomEvent("click"));

    expect(handler).toHaveBeenCalledTimes(2);
    const { detail } = handler.mock.calls[1][0];
    expect(detail.origin.iso2Code).toBe("AR");
    expect(detail.destination.iso2Code).toBe("CA");
  });

  it("shows a route summary when the route is complete", async () => {
    const element = createComponent();
    const [origin, destination] = explorers(element);

    origin.dispatchEvent(new CustomEvent("countryselect", { detail: CANADA }));
    await flushPromises();
    expect(element.shadowRoot.textContent).not.toContain("Canada →");

    destination.dispatchEvent(
      new CustomEvent("countryselect", { detail: ARGENTINA })
    );
    await flushPromises();

    expect(element.shadowRoot.textContent).toContain(
      "Canada (CA) → Argentina (AR)"
    );
  });
});
