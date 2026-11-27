import { LightningElement, api } from "lwc";
import getCountry from "@salesforce/apex/CountryController.getCountry";
import resyncCountry from "@salesforce/apex/CountryController.resyncCountry";

export default class CountrySearch extends LightningElement {
  @api variant = "full";

  query = "";
  country;
  errorMessage;
  isLoading = false;

  get isLine() {
    return this.variant === "line";
  }

  get isSearchDisabled() {
    return !this.query.trim() || this.isLoading;
  }

  handleQueryChange(event) {
    this.query = event.target.value;
    this.country = undefined;
    this.errorMessage = undefined;
  }

  handleKeyUp(event) {
    if (event.key === "Enter" && !this.isSearchDisabled) {
      this.handleSearch();
    }
  }

  async handleSearch() {
    this.isLoading = true;
    this.country = undefined;
    this.errorMessage = undefined;
    try {
      this.country = await getCountry({ query: this.query.trim() });
      this.notifySelection();
    } catch (error) {
      this.errorMessage = this.reduceError(error);
    } finally {
      this.isLoading = false;
    }
  }

  async handleResync(event) {
    this.isLoading = true;
    this.errorMessage = undefined;
    try {
      this.country = await resyncCountry({
        recordId: event.detail.recordId,
      });
      this.notifySelection();
    } catch (error) {
      this.errorMessage = this.reduceError(error);
    } finally {
      this.isLoading = false;
    }
  }

  handleClear() {
    this.country = undefined;
    this.query = "";
  }

  notifySelection() {
    if (!this.country) {
      return;
    }
    this.dispatchEvent(
      new CustomEvent("countryselect", { detail: this.country })
    );
  }

  reduceError(error) {
    if (Array.isArray(error?.body)) {
      return error.body.map((e) => e.message).join(", ");
    }
    return error?.body?.message || error?.message || "Unknown error";
  }
}
