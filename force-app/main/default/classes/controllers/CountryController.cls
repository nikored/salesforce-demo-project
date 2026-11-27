/**
 * Aura/LWC entry point for country lookups. Thin by design: validation and
 * exception translation only; orchestration lives in CountryProfileService.
 */
public with sharing class CountryController {
  @AuraEnabled
  public static CountryData getCountry(String query) {
    if (String.isBlank(query)) {
      throwHandled('Enter a country name or ISO-2 code.');
    }
    try {
      CountryData data = new CountryProfileService().getByTerm(query.trim());
      if (data == null) {
        throwHandled('No country found for "' + query.trim() + '".');
      }
      return data;
    } catch (AuraHandledException e) {
      throw e;
    } catch (Exception e) {
      throwHandled(e.getMessage());
      return null;
    }
  }

  @AuraEnabled(cacheable=true)
  public static CountryData getCountryById(Id recordId) {
    if (recordId == null) {
      throwHandled('No Country Profile record Id was provided.');
    }
    try {
      CountryData data = new CountryProfileService().getById(recordId);
      if (data == null) {
        throwHandled('Country Profile record not found.');
      }
      return data;
    } catch (AuraHandledException e) {
      throw e;
    } catch (Exception e) {
      throwHandled(e.getMessage());
      return null;
    }
  }

  @AuraEnabled
  public static CountryData resyncCountry(Id recordId) {
    if (recordId == null) {
      throwHandled('No Country Profile record Id was provided.');
    }
    try {
      CountryData data = new CountryProfileService().resync(recordId);
      if (data == null) {
        throwHandled('Country Profile record not found.');
      }
      return data;
    } catch (AuraHandledException e) {
      throw e;
    } catch (Exception e) {
      throwHandled(e.getMessage());
      return null;
    }
  }

  // AuraHandledException swallows the constructor message unless setMessage
  // is called, so always route through here.
  private static void throwHandled(String message) {
    AuraHandledException e = new AuraHandledException(message);
    e.setMessage(message);
    throw e;
  }
}
