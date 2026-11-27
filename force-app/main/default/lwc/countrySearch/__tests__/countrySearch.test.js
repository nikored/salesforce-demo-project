import { createElement } from "lwc";
import CountrySearch from "c/countrySearch";
import getCountry from "@salesforce/apex/CountryController.getCountry";
import resyncCountry from "@salesforce/apex/CountryController.resyncCountry";

jest.mock(
  "@salesforce/apex/CountryController.getCountry",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

jest.mock(
  "@salesforce/apex/CountryController.resyncCountry",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const COUNTRY = {
  iso2Code: "CA",
  name: "Canada",
  region: "Americas",
  flagUrl: "https://flags.restcountries.com/v5/w320/ca.png",
  source: "CACHE",
  sourceStatus: "Synced",
};

const flushPromises = () => new Promise((resolve) => setTimeout(resolve, 0));

function createComponent(props = {}) {
  const element = createElement("c-country-search", { is: CountrySearch });
  Object.assign(element, props);
  document.body.appendChild(element);
  return element;
}

function typeQuery(element, value) {
  const input = element.shadowRoot.querySelector("lightning-input");
  input.value = value;
  input.dispatchEvent(new CustomEvent("change"));
}

describe("c-country-search", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("disables search until a query is entered", () => {
    const element = createComponent();

    const button = element.shadowRoot.querySelector("lightning-button");
    expect(button.disabled).toBe(true);

    typeQuery(element, "Canada");
    return flushPromises().then(() => {
      expect(button.disabled).toBe(false);
    });
  });

  it("queries Apex and renders the full profile by default", async () => {
    getCountry.mockResolvedValue(COUNTRY);
    const element = createComponent();
    typeQuery(element, "Canada");

    element.shadowRoot.querySelector("lightning-button").click();
    await flushPromises();

    expect(getCountry).toHaveBeenCalledWith({ query: "Canada" });
    const profile = element.shadowRoot.querySelector("c-country-profile");
    expect(profile.country).toEqual(COUNTRY);
    expect(profile.loading).toBe(false);
    expect(element.shadowRoot.querySelector("c-country-chip")).toBeNull();
  });

  it("fires countryselect after a successful search", async () => {
    getCountry.mockResolvedValue(COUNTRY);
    const element = createComponent();
    const handler = jest.fn();
    element.addEventListener("countryselect", handler);
    typeQuery(element, "Canada");

    element.shadowRoot.querySelector("lightning-button").click();
    await flushPromises();

    expect(handler).toHaveBeenCalledTimes(1);
    expect(handler.mock.calls[0][0].detail).toEqual(COUNTRY);
  });

  it("shows the Apex error message when the call fails", async () => {
    getCountry.mockRejectedValue({ body: { message: "Quota frozen" } });
    const element = createComponent();
    typeQuery(element, "CA");

    element.shadowRoot.querySelector("lightning-button").click();
    await flushPromises();

    const alert = element.shadowRoot.querySelector('[role="alert"]');
    expect(alert.textContent).toContain("Quota frozen");
    expect(
      element.shadowRoot.querySelector("c-country-profile").country
    ).toBeUndefined();
  });

  it("clears previous results when the query changes", async () => {
    getCountry.mockResolvedValue(COUNTRY);
    const element = createComponent();
    typeQuery(element, "Canada");
    element.shadowRoot.querySelector("lightning-button").click();
    await flushPromises();

    typeQuery(element, "Japan");
    await flushPromises();

    expect(
      element.shadowRoot.querySelector("c-country-profile").country
    ).toBeUndefined();
  });

  it("re-syncs a cached result through Apex", async () => {
    const cached = { ...COUNTRY, recordId: "a01000000000000AAA" };
    const refreshed = { ...cached, region: "North America" };
    getCountry.mockResolvedValue(cached);
    resyncCountry.mockResolvedValue(refreshed);
    const element = createComponent();
    typeQuery(element, "Canada");
    element.shadowRoot.querySelector("lightning-button").click();
    await flushPromises();

    const profile = element.shadowRoot.querySelector("c-country-profile");
    profile.dispatchEvent(
      new CustomEvent("resync", { detail: { recordId: cached.recordId } })
    );
    await flushPromises();

    expect(resyncCountry).toHaveBeenCalledWith({
      recordId: cached.recordId,
    });
    expect(
      element.shadowRoot.querySelector("c-country-profile").country
    ).toEqual(refreshed);
  });

  it("shows an error when re-sync fails", async () => {
    const cached = { ...COUNTRY, recordId: "a01000000000000AAA" };
    getCountry.mockResolvedValue(cached);
    resyncCountry.mockRejectedValue({ body: { message: "Quota frozen" } });
    const element = createComponent();
    typeQuery(element, "Canada");
    element.shadowRoot.querySelector("lightning-button").click();
    await flushPromises();

    const profile = element.shadowRoot.querySelector("c-country-profile");
    profile.dispatchEvent(
      new CustomEvent("resync", { detail: { recordId: cached.recordId } })
    );
    await flushPromises();

    const alert = element.shadowRoot.querySelector('[role="alert"]');
    expect(alert.textContent).toContain("Quota frozen");
  });

  describe("line variant", () => {
    it("renders a removable chip instead of the profile", async () => {
      getCountry.mockResolvedValue(COUNTRY);
      const element = createComponent({ variant: "line" });
      typeQuery(element, "Canada");
      element.shadowRoot.querySelector("lightning-button").click();
      await flushPromises();

      expect(element.shadowRoot.querySelector("c-country-profile")).toBeNull();
      const chip = element.shadowRoot.querySelector("c-country-chip");
      expect(chip.country).toEqual(COUNTRY);
      expect(chip.removable).toBe(true);
    });

    it("clears the chip when the user asks to change the country", async () => {
      getCountry.mockResolvedValue(COUNTRY);
      const element = createComponent({ variant: "line" });
      typeQuery(element, "Canada");
      element.shadowRoot.querySelector("lightning-button").click();
      await flushPromises();

      element.shadowRoot
        .querySelector("c-country-chip")
        .dispatchEvent(new CustomEvent("change"));
      await flushPromises();

      const chip = element.shadowRoot.querySelector("c-country-chip");
      expect(chip.country).toBeUndefined();
    });
  });
});
