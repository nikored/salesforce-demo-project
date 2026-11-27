import { LightningElement, api } from "lwc";

/**
 * Route picker: two lean country explorers (origin + destination).
 * Once both countries are selected it fires a `locationschange` event whose
 * detail is `{ origin, destination }` — two CountryData DTOs.
 */
export default class FlightLocationPicker extends LightningElement {
  @api title = "Route";

  origin;
  destination;

  get hasRoute() {
    return !!(this.origin && this.destination);
  }

  get isSwapDisabled() {
    return !this.hasRoute;
  }

  get routeSummary() {
    if (!this.hasRoute) {
      return "";
    }
    return `${this.origin.name} (${this.origin.iso2Code}) → ${this.destination.name} (${this.destination.iso2Code})`;
  }

  handleOriginSelect(event) {
    this.origin = event.detail;
    this.notifyIfComplete();
  }

  handleDestinationSelect(event) {
    this.destination = event.detail;
    this.notifyIfComplete();
  }

  handleSwap() {
    if (!this.hasRoute) {
      return;
    }
    const previous = this.origin;
    this.origin = this.destination;
    this.destination = previous;
    this.notifyIfComplete();
  }

  notifyIfComplete() {
    if (!this.hasRoute) {
      return;
    }
    this.dispatchEvent(
      new CustomEvent("locationschange", {
        detail: { origin: this.origin, destination: this.destination },
      })
    );
  }
}
