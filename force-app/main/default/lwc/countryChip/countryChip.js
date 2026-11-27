import { LightningElement, api } from "lwc";

/**
 * Compact one-line rendering of a country: flag, name and ISO-2 code.
 * Fires a `change` event when the user clicks the clear affordance.
 */
export default class CountryChip extends LightningElement {
  @api country;
  @api removable = false;

  get hasCountry() {
    return !!this.country;
  }

  get flagAlt() {
    return this.country ? `${this.country.name} flag` : "Country flag";
  }

  get ariaLabel() {
    return this.country
      ? `Selected country ${this.country.name} (${this.country.iso2Code})`
      : "Selected country";
  }

  handleChange() {
    this.dispatchEvent(new CustomEvent("change"));
  }
}
