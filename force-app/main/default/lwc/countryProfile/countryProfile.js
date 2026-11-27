import { LightningElement, api } from "lwc";

export default class CountryProfile extends LightningElement {
  @api country;
  @api loading = false;

  get hasCountry() {
    return !!this.country;
  }

  get flagAlt() {
    return this.country ? `${this.country.name} flag` : "Country flag";
  }

  get ariaLabel() {
    return this.country
      ? `Country information for ${this.country.name}`
      : "Country information";
  }

  get isStale() {
    return this.country?.sourceStatus === "Stale";
  }

  get canResync() {
    return !!this.country?.recordId;
  }

  handleResync() {
    this.dispatchEvent(
      new CustomEvent("resync", {
        detail: { recordId: this.country.recordId },
      })
    );
  }

  get sourceLabel() {
    if (this.isStale) {
      return "Cached (stale)";
    }
    return this.country?.source === "CALLOUT" ? "Live" : "Cached";
  }

  get sourceVariant() {
    if (this.isStale) {
      return "warning";
    }
    return this.country?.source === "CALLOUT" ? "success" : "neutral";
  }
}
