import { createElement } from "lwc";
import CountryExplorer from "c/countryExplorer";
import getCountryById from "@salesforce/apex/CountryController.getCountryById";
import resyncCountry from "@salesforce/apex/CountryController.resyncCountry";

jest.mock(
  "@salesforce/apex/CountryController.getCountryById",
  () => {
    const { createApexTestWireAdapter } = jest.requireActual(
      "@salesforce/wire-service-jest-util"
    );
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);

jest.mock(
  "@salesforce/apex/CountryController.resyncCountry",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const getCountryByIdAdapter = getCountryById;

const COUNTRY = {
  recordId: "a01000000000000AAA",
  iso2Code: "CA",
  name: "Canada",
  flagUrl: "https://flags.restcountries.com/v5/w320/ca.png",
  source: "CACHE",
  sourceStatus: "Synced",
};

const flushPromises = () => new Promise((resolve) => setTimeout(resolve, 0));

function createComponent(props = {}) {
  const element = createElement("c-country-explorer", { is: CountryExplorer });
  Object.assign(element, props);
  document.body.appendChild(element);
  return element;
}

describe("c-country-explorer", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("renders the search component when no record Id is set", async () => {
    const element = createComponent();
    await flushPromises();

    expect(element.shadowRoot.querySelector("c-country-search")).not.toBeNull();
    expect(element.shadowRoot.querySelector("c-country-profile")).toBeNull();
  });

  it("skips search and renders the record when a record Id is set", async () => {
    const element = createComponent({ recordId: COUNTRY.recordId });
    getCountryByIdAdapter.emit(COUNTRY);
    await flushPromises();

    expect(element.shadowRoot.querySelector("c-country-search")).toBeNull();
    const profile = element.shadowRoot.querySelector("c-country-profile");
    expect(profile).not.toBeNull();
    expect(profile.country).toEqual(COUNTRY);
  });

  it("shows an error when the record fails to load", async () => {
    const element = createComponent({ recordId: COUNTRY.recordId });
    getCountryByIdAdapter.error({ message: "Record not found" });
    await flushPromises();

    const alert = element.shadowRoot.querySelector('[role="alert"]');
    expect(alert.textContent).toContain("Record not found");
  });

  it("re-syncs the rendered record through Apex", async () => {
    const refreshed = { ...COUNTRY, region: "North America" };
    resyncCountry.mockResolvedValue(refreshed);
    const element = createComponent({ recordId: COUNTRY.recordId });
    getCountryByIdAdapter.emit(COUNTRY);
    await flushPromises();

    const profile = element.shadowRoot.querySelector("c-country-profile");
    profile.dispatchEvent(
      new CustomEvent("resync", { detail: { recordId: COUNTRY.recordId } })
    );
    await flushPromises();

    expect(resyncCountry).toHaveBeenCalledWith({
      recordId: COUNTRY.recordId,
    });
    expect(
      element.shadowRoot.querySelector("c-country-profile").country
    ).toEqual(refreshed);
  });

  it("forwards countryselect from the lean search variant", async () => {
    const element = createComponent({ variant: "line" });
    await flushPromises();

    const search = element.shadowRoot.querySelector("c-country-search");
    expect(search.variant).toBe("line");

    const handler = jest.fn();
    element.addEventListener("countryselect", handler);
    search.dispatchEvent(new CustomEvent("countryselect", { detail: COUNTRY }));

    expect(handler).toHaveBeenCalledTimes(1);
    expect(handler.mock.calls[0][0].detail).toEqual(COUNTRY);
  });

  it("renders a chip for a pre-selected record in line variant", async () => {
    const element = createComponent({
      recordId: COUNTRY.recordId,
      variant: "line",
    });
    getCountryByIdAdapter.emit(COUNTRY);
    await flushPromises();

    expect(element.shadowRoot.querySelector("c-country-profile")).toBeNull();
    const chip = element.shadowRoot.querySelector("c-country-chip");
    expect(chip.country).toEqual(COUNTRY);
  });
});
