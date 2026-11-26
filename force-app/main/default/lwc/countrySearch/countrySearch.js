import { LightningElement } from "lwc";
import getCountry from "@salesforce/apex/CountryController.getCountry";
import resyncCountry from "@salesforce/apex/CountryController.resyncCountry";

export default class CountrySearch extends LightningElement {
  query = "";
  country;
  errorMessage;
  isLoading = false;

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
