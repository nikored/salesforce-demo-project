/**
 * Raised by SeatInventoryService when a flight cannot be booked (departed,
 * cancelled, no aircraft) or a cabin is full. Extends ValidationException
 * because it is a business-rule failure, but controllers translate it to
 * HTTP 409 (Conflict — sold out or not bookable) instead of 422.
 */
public class SeatUnavailableException extends ValidationException {
}
