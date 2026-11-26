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
  lastSynced: "2026-11-25T00:00:00Z",
  sourceStatus: "Synced",
  source: "CALLOUT",
};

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

  it("renders the flag from the flag CDN with alt text", () => {
    const element = createComponent({ country: COUNTRY });

    const img = element.shadowRoot.querySelector(".flag-frame img");
    expect(img.src).toBe(COUNTRY.flagUrl);
    expect(img.alt).toBe("Canada flag");
  });

  it("renders the country name, ISO badge and official name subtitle", () => {
    const element = createComponent({ country: COUNTRY });

    expect(element.shadowRoot.querySelector(".country-name").textContent).toBe(
      "Canada"
    );
    expect(element.shadowRoot.querySelector(".iso-badge").textContent).toBe(
      "CA"
    );
    expect(
      element.shadowRoot.querySelector(".country-subtitle").textContent
    ).toBe("Canada");
  });

  it("hides the subtitle when there is no official name", () => {
    const element = createComponent({
      country: { ...COUNTRY, officialName: undefined },
    });

    expect(element.shadowRoot.querySelector(".country-subtitle")).toBeNull();
  });

  it("renders the driving side as a pill", () => {
    const element = createComponent({ country: COUNTRY });

    const pill = element.shadowRoot.querySelector(".driving-pill");
    expect(pill.textContent).toContain("Right");
    expect(pill.querySelector(".driving-dot")).not.toBeNull();
  });

  it("renders the country fields", () => {
    const element = createComponent({ country: COUNTRY });

    const text = element.shadowRoot.textContent;
    expect(text).toContain("Americas");
    expect(text).toContain("Canadian dollar");
    expect(text).toContain("English, French");
    expect(text).toContain("+1");
    expect(text).toContain("UTC-08:00, UTC-05:00");
    expect(text).toContain("Right");
  });

  it("badges live callout data", () => {
    const element = createComponent({ country: COUNTRY });

    const badge = element.shadowRoot.querySelector("lightning-badge");
    expect(badge.label).toBe("Live");
  });

  it("badges cached data", () => {
    const element = createComponent({
      country: { ...COUNTRY, source: "CACHE" },
    });

    const badge = element.shadowRoot.querySelector("lightning-badge");
    expect(badge.label).toBe("Cached");
  });

  it("warns on stale cached data", () => {
    const element = createComponent({
      country: { ...COUNTRY, source: "CACHE", sourceStatus: "Stale" },
    });

    const badge = element.shadowRoot.querySelector("lightning-badge");
    expect(badge.label).toBe("Cached (stale)");
    expect(badge.variant).toBe("warning");
  });

  it("shows a Schengen badge when applicable", () => {
    const element = createComponent({
      country: { ...COUNTRY, isSchengen: true },
    });

    const badges = [...element.shadowRoot.querySelectorAll("lightning-badge")];
    expect(badges.some((b) => b.label === "Schengen")).toBe(true);
  });

  it("renders nothing when no country is provided", () => {
    const element = createComponent();

    expect(element.shadowRoot.querySelector(".country-widget")).toBeNull();
    expect(element.shadowRoot.querySelector("img")).toBeNull();
  });

  it("shows a spinner while loading", () => {
    const element = createComponent({ loading: true });

    expect(
      element.shadowRoot.querySelector("lightning-spinner")
    ).not.toBeNull();
  });

  it("shows a Re-sync button when the country has a record Id", () => {
    const element = createComponent({ country: COUNTRY });

    const button = element.shadowRoot.querySelector("lightning-button");
    expect(button).not.toBeNull();
    expect(button.label).toBe("Re-sync");
  });

  it("hides the Re-sync button when the country has no record Id", () => {
    const element = createComponent({
      country: { ...COUNTRY, recordId: undefined },
    });

    expect(element.shadowRoot.querySelector("lightning-button")).toBeNull();
  });

  it("dispatches a resync event with the record Id on click", () => {
    const element = createComponent({ country: COUNTRY });
    const listener = jest.fn();
    element.addEventListener("resync", listener);

    element.shadowRoot.querySelector("lightning-button").click();

    expect(listener).toHaveBeenCalledTimes(1);
    expect(listener.mock.calls[0][0].detail).toEqual({
      recordId: COUNTRY.recordId,
    });
  });

  it("disables the Re-sync button while loading", () => {
    const element = createComponent({ country: COUNTRY, loading: true });

    expect(element.shadowRoot.querySelector("lightning-button").disabled).toBe(
      true
    );
  });
});
