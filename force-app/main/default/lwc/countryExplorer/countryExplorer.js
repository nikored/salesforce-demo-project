import { LightningElement, api, wire } from "lwc";
import getCountryById from "@salesforce/apex/CountryController.getCountryById";
import resyncCountry from "@salesforce/apex/CountryController.resyncCountry";

export default class CountryExplorer extends LightningElement {
  @api recordId;
  @api variant = "full";

  country;
  errorMessage;
  isLoading = false;

  connectedCallback() {
    this.isLoading = this.hasRecordId;
  }

  get hasRecordId() {
    return !!this.recordId;
  }

  get isLine() {
    return this.variant === "line";
  }

  @wire(getCountryById, { recordId: "$recordId" })
  wiredCountry({ data, error }) {
    this.isLoading = false;
    if (data) {
      this.country = data;
      this.errorMessage = undefined;
    } else if (error) {
      this.country = undefined;
      this.errorMessage = this.reduceError(error);
    }
  }

  handleCountrySelect(event) {
    this.dispatchEvent(
      new CustomEvent("countryselect", { detail: event.detail })
    );
  }

  async handleResync(event) {
    this.isLoading = true;
    this.errorMessage = undefined;
    try {
      this.country = await resyncCountry({
        recordId: event.detail.recordId,
      });
    } catch (error) {
      this.errorMessage = this.reduceError(error);
    } finally {
      this.isLoading = false;
    }
  }

  reduceError(error) {
    if (Array.isArray(error?.body)) {
      return error.body.map((e) => e.message).join(", ");
    }
    return error?.body?.message || error?.message || "Unknown error";
  }
}
