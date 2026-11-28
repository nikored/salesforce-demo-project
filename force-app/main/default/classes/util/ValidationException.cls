/**
 * Raised when a booking request fails input or business-rule validation.
 * Controllers translate it to HTTP 422 (Unprocessable Entity). Virtual so
 * SeatUnavailableException can narrow it to HTTP 409.
 */
public virtual class ValidationException extends Exception {
}
