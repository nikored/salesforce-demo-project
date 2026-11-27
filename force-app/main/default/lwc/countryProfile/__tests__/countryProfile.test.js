import { createElement } from "lwc";
import CountryProfile from "c/countryProfile";

const COUNTRY = {
  recordId: "a01000000000000AAA",
  iso2Code: "CA",
  name: "Canada",
  officialName: "Canada",
  region: "Americas",
  currencies: "Canadian dollar",
  languages: "English, French",
  callingCode: "+1",
  timezones: "UTC-08:00, UTC-05:00",
  drivingSide: "Right",
  isSchengen: false,
  flagUrl: "https://flags.restcountries.com/v5/w320/ca.png",
  source: "CACHE",
  sourceStatus: "Synced",
};

const flushPromises = () => new Promise((resolve) => setTimeout(resolve, 0));

function createComponent(props = {}) {
  const element = createElement("c-country-profile", { is: CountryProfile });
  Object.assign(element, props);
  document.body.appendChild(element);
  return element;
}

describe("c-country-profile", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it("renders nothing without a country", () => {
    const element = createComponent();
    expect(element.shadowRoot.querySelector(".country-widget")).toBeNull();
  });

  it("shows a spinner while loading", () => {
    const element = createComponent({ loading: true });
    expect(
      element.shadowRoot.querySelector("lightning-spinner")
    ).not.toBeNull();
  });

  it("renders the country details", () => {
    const element = createComponent({ country: COUNTRY });

    expect(element.shadowRoot.querySelector(".country-name").textContent).toBe(
      "Canada"
    );
    expect(element.shadowRoot.querySelector(".iso-badge").textContent).toBe(
      "CA"
    );
    const img = element.shadowRoot.querySelector("img");
    expect(img.src).toBe(COUNTRY.flagUrl);
    expect(img.alt).toBe("Canada flag");
    expect(element.shadowRoot.textContent).toContain("Canadian dollar");
    expect(element.shadowRoot.textContent).toContain("Right");
  });

  it("labels a cached record as Cached", () => {
    const element = createComponent({ country: COUNTRY });
    const badge = element.shadowRoot.querySelector("lightning-badge");
    expect(badge.label).toBe("Cached");
  });

  it("labels a live callout result as Live", () => {
    const element = createComponent({
      country: { ...COUNTRY, source: "CALLOUT" },
    });
    const badge = element.shadowRoot.querySelector("lightning-badge");
    expect(badge.label).toBe("Live");
  });

  it("marks stale records and shows the Schengen badge when applicable", () => {
    const element = createComponent({
      country: { ...COUNTRY, sourceStatus: "Stale", isSchengen: true },
    });
    const badges = element.shadowRoot.querySelectorAll("lightning-badge");
    const labels = [...badges].map((badge) => badge.label);
    expect(labels).toContain("Cached (stale)");
    expect(labels).toContain("Schengen");
  });

  it("hides the re-sync button without a record Id", () => {
    const element = createComponent({
      country: { ...COUNTRY, recordId: undefined },
    });
    expect(element.shadowRoot.querySelector("lightning-button")).toBeNull();
  });

  it("fires resync with the record Id", async () => {
    const element = createComponent({ country: COUNTRY });
    const handler = jest.fn();
    element.addEventListener("resync", handler);

    element.shadowRoot.querySelector("lightning-button").click();
    await flushPromises();

    expect(handler).toHaveBeenCalledTimes(1);
    expect(handler.mock.calls[0][0].detail).toEqual({
      recordId: COUNTRY.recordId,
    });
  });
});
