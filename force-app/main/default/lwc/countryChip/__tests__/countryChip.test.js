import { createElement } from "lwc";
import CountryChip from "c/countryChip";

const COUNTRY = {
  recordId: "a01000000000000AAA",
  iso2Code: "CA",
  name: "Canada",
  flagUrl: "https://flags.restcountries.com/v5/w320/ca.png",
};

function createComponent(props = {}) {
  const element = createElement("c-country-chip", { is: CountryChip });
  Object.assign(element, props);
  document.body.appendChild(element);
  return element;
}

describe("c-country-chip", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it("renders nothing without a country", () => {
    const element = createComponent();
    expect(element.shadowRoot.querySelector(".chip")).toBeNull();
  });

  it("renders flag, name and ISO code in one line", () => {
    const element = createComponent({ country: COUNTRY });
    const img = element.shadowRoot.querySelector("img");
    expect(img.src).toBe(COUNTRY.flagUrl);
    expect(img.alt).toBe("Canada flag");
    expect(element.shadowRoot.querySelector(".chip-name").textContent).toBe(
      "Canada"
    );
    expect(element.shadowRoot.querySelector(".iso-badge").textContent).toBe(
      "CA"
    );
  });

  it("hides the clear button when not removable", () => {
    const element = createComponent({ country: COUNTRY });
    expect(
      element.shadowRoot.querySelector("lightning-button-icon")
    ).toBeNull();
  });

  it("fires change when the clear button is clicked", () => {
    const element = createComponent({ country: COUNTRY, removable: true });
    const handler = jest.fn();
    element.addEventListener("change", handler);

    element.shadowRoot
      .querySelector("lightning-button-icon")
      .dispatchEvent(new CustomEvent("click"));

    expect(handler).toHaveBeenCalledTimes(1);
  });
});
