/**
 * Business-rule conflict that is not a seat-inventory failure (e.g. booking
 * already cancelled). Controllers map it to HTTP 409 like SeatUnavailableException.
 */
public class ConflictException extends ValidationException {
}
