/**
 * Raised by integration clients when an upstream call fails (non-2xx,
 * timeout, malformed payload). Controllers translate it for the UI.
 */
public class IntegrationException extends Exception {
}
