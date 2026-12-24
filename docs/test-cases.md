# Test cases - Restful Booker API

Every automated assertion in the Postman collection carries one of these IDs, so a failing test points back at a written case. Cases are grouped by the folder they run in.

`88` cases in total: `81` automated, `7` manual.

## 01 Service health and authentication

Is the service up, and does the token endpoint behave. The token from 01.02 is stored in a collection variable and every authenticated request later in the run uses it.

| ID | Test case | Type | Expected | Request |
| --- | --- | --- | --- | --- |
| TC-001 | Health check returns 201 Created | positive | HTTP 201 | 01.01 Health check (GET /ping) |
| TC-002 | Health check body is the documented Created text | contract | Body text 'Created' | 01.01 Health check (GET /ping) |
| TC-003 | Valid credentials return 200 | positive | HTTP 200 | 01.02 Create token - valid credentials |
| TC-004 | Response contains a token field of the expected shape | contract | token is a 15 character alphanumeric string | 01.02 Create token - valid credentials |
| TC-005 | Token is stored for the rest of the run | positive | collection variable token is set | 01.02 Create token - valid credentials |
| TC-006 | Wrong password does not issue a token | negative | No token in the body (OBS-01: status is 200, not 401) | 01.03 Create token - wrong password |
| TC-007 | Wrong password answers with the reason field | contract | Body {"reason":"Bad credentials"} and HTTP 200 (OBS-01) | 01.03 Create token - wrong password |
| TC-008 | Empty body is rejected without a token | negative | No token issued; 200 with reason (OBS-01) | 01.04 Create token - empty body |
| TC-009 | GET /booking works with no token | positive | HTTP 200 and a JSON array | 01.05 Anonymous read is allowed |

## 02 Read - the collection and a single booking

Read paths, error paths, and the shape of the booking object. The first request captures a real booking id so nothing later in the run is hard-coded.

| ID | Test case | Type | Expected | Request |
| --- | --- | --- | --- | --- |
| TC-010 | List returns 200 and a JSON array | positive | HTTP 200, array | 02.01 List all bookings |
| TC-011 | Every list item has a numeric bookingid | contract | Each item: {bookingid:number} | 02.01 List all bookings |
| TC-012 | List endpoint answers in under 5 seconds | performance | Response time < 5000 ms (observed ~430 ms for ~2100 ids, 39 KB) | 02.01 List all bookings |
| TC-013 | A known booking returns 200 | positive | HTTP 200 | 02.02 Get a single booking by id |
| TC-014 | Booking object has the documented fields and types | contract | firstname/lastname string, totalprice number, depositpaid boolean, bookingdates.checkin and checkout ISO dates | 02.02 Get a single booking by id |
| TC-015 | Check-in and check-out are ISO 8601 dates | contract | YYYY-MM-DD | 02.02 Get a single booking by id |
| TC-016 | Response declares JSON with a charset | contract | content-type: application/json; charset=utf-8 | 02.02 Get a single booking by id |
| TC-017 | Unknown id returns 404 | negative | HTTP 404 | 02.03 Get a booking that does not exist |
| TC-018 | Non-numeric id returns 404 | negative | HTTP 404 | 02.04 Get a booking with a non-numeric id |
| TC-019 | Error body is machine readable | contract | A JSON error object (OBS-03: body is the plain text 'Not Found') | 02.04 Get a booking with a non-numeric id |
| TC-020 | Id 0 returns 404 | negative | HTTP 404 | 02.05 Get booking id zero |
| TC-021 | Overlong id returns 404, not 500 | negative | HTTP 404 | 02.06 Get booking with an id beyond the range |
| TC-022 | Accept: application/xml returns an XML body | positive | Body starts with an XML declaration | 02.07 Get a booking as XML |
| TC-023 | XML response declares an XML content type | contract | content-type contains xml (OBS-04: it is text/html) | 02.07 Get a booking as XML |

## 03 Create

Creating bookings, including the payload shapes that should be refused. Bookings made here are captured by id and deleted again in folder 08, so a run leaves the service as it found it.

| ID | Test case | Type | Expected | Request |
| --- | --- | --- | --- | --- |
| TC-024 | Create returns 200 | positive | HTTP 200 | 03.01 Create a booking with a valid payload |
| TC-025 | Create returns the new booking id | contract | bookingid is a positive number | 03.01 Create a booking with a valid payload |
| TC-026 | Create echoes the payload it accepted | contract | Echo matches the request, including bookingdates | 03.01 Create a booking with a valid payload |
| TC-027 | Created booking id is unique | contract | New id is not the seed id | 03.01 Create a booking with a valid payload |
| TC-028 | Created booking can be read back | positive | HTTP 200 | 03.02 Read back the booking just created |
| TC-029 | Persisted values match what was created | contract | Same names, price, dates | 03.02 Read back the booking just created |
| TC-030 | Missing required fields are rejected as a client error | negative | HTTP 400 with a validation message (OBS-05: 500 Internal Server Error) | 03.03 Create with required fields missing |
| TC-031 | The rejection does not create a booking | negative | No bookingid in the response | 03.03 Create with required fields missing |
| TC-032 | A non-ISO date is refused | negative | HTTP 400 (OBS-06: 200, and the date is stored corrupted) | 03.04 Create with an invalid date format |
| TC-033 | An accepted date is still a valid ISO date | contract | If accepted, the stored value matches YYYY-MM-DD | 03.04 Create with an invalid date format |
| TC-034 | A non-numeric totalprice is refused | negative | HTTP 400 (OBS-07: 200, totalprice silently becomes null) | 03.05 Create with wrong value types |
| TC-035 | A non-boolean depositpaid is refused | negative | HTTP 400 (OBS-07: the string "yes" is coerced to true) | 03.05 Create with wrong value types |
| TC-036 | A negative totalprice is refused | negative | HTTP 400 (OBS-08: accepted and stored as -50) | 03.06 Create with a negative total price |
| TC-037 | Unknown fields are not persisted | contract | Echo has no unexpectedField | 03.07 Create with an unknown extra field |
| TC-038 | Create still succeeds with an unknown field | positive | HTTP 200 | 03.07 Create with an unknown extra field |
| TC-039 | Arabic names round-trip without corruption | contract | Echo is byte-identical | 03.08 Create with a non-Latin name |
| TC-040 | A 500 character name is stored without truncation | contract | 200 and the stored value is 500 characters | 03.09 Create with a 500 character first name |

## 04 Update - PUT, PATCH and authorisation

Two update verbs with different contracts, and the three ways an unauthenticated write can be attempted. The docs say PUT and PATCH need a token in a Cookie header or Basic auth.

| ID | Test case | Type | Expected | Request |
| --- | --- | --- | --- | --- |
| TC-041 | Authenticated PUT returns 200 | positive | HTTP 200 | 04.01 PUT the full representation |
| TC-042 | PUT applies every field sent | contract | All values updated | 04.01 PUT the full representation |
| TC-043 | A partial PUT is refused | negative | HTTP 400 | 04.03 PUT with only one field |
| TC-044 | A refused PUT changes nothing | contract | Booking still has the 04.01 values | 04.03 PUT with only one field |
| TC-045 | Basic auth is accepted for PUT | positive | HTTP 200 and totalprice 320 | 04.04 PUT with Basic auth instead of a cookie |
| TC-046 | A misspelled required field is refused | negative | HTTP 400 | 04.05 PUT with a misspelled field name |
| TC-047 | Partial PATCH returns 200 | positive | HTTP 200 | 04.06 PATCH a single field |
| TC-048 | PATCH changes the field it was sent | contract | totalprice 999 | 04.06 PATCH a single field |
| TC-049 | PATCH leaves the other fields alone | contract | lastname, dates and additionalneeds unchanged | 04.06 PATCH a single field |
| TC-050 | Unknown PATCH field is ignored, valid field applies | contract | 200, totalprice 1000, no unknownPatchField in the echo | 04.07 PATCH with an unknown field |
| TC-051 | A body sent as text/plain is refused | negative | HTTP 400 or 415 (OBS-09: 200 and the change is silently dropped) | 04.08 PATCH with a text/plain content type |
| TC-052 | Unauthenticated PUT is refused | negative | HTTP 403 | 04.09 PUT with no credentials |
| TC-053 | An unissued token is refused | negative | HTTP 403 | 04.10 PUT with an invalid token |
| TC-054 | A Bearer token is not accepted | negative | HTTP 403 (documented: cookie or Basic auth only) | 04.11 PUT with a Bearer token |
| TC-055 | Unauthenticated PATCH is refused | negative | HTTP 403 | 04.12 PATCH with no credentials |

## 05 Delete and the booking lifecycle

The full life of one booking: create, delete, read, delete again. 05.01 creates a disposable booking so the delete checks never touch the booking folder 04 was updating.

| ID | Test case | Type | Expected | Request |
| --- | --- | --- | --- | --- |
| TC-056 | Disposable booking is created | positive | HTTP 200 with an id | 05.01 Create a disposable booking |
| TC-057 | Authenticated DELETE returns 201 Created | positive | HTTP 201 (documented as the default 201 response; OBS-10 notes 201 is unusual for a delete) | 05.02 DELETE an existing booking |
| TC-058 | A deleted booking is gone | positive | HTTP 404 | 05.03 Read the booking that was just deleted |
| TC-059 | A repeat DELETE answers 404 | negative | HTTP 404 (OBS-11: answers 405 Method Not Allowed) | 05.04 DELETE the same booking a second time |
| TC-060 | Unauthenticated DELETE is refused | negative | HTTP 403 | 05.05 DELETE with no credentials |
| TC-061 | DELETE with an unissued token is refused | negative | HTTP 403 | 05.06 DELETE with an invalid token |

## 06 Filtering the id list

The only query surface the API documents: firstname, lastname, checkin, checkout. Each filter test creates its own booking with a name nobody else uses, so the result cannot depend on seed data.

| ID | Test case | Type | Expected | Request |
| --- | --- | --- | --- | --- |
| TC-062 | Filter fixture booking is created | positive | HTTP 200 with an id | 06.01 Create a booking with a unique name |
| TC-063 | Filter returns only the matching booking | positive | Array of one item holding filterBookingId | 06.02 Filter by first name |
| TC-064 | Name filtering is case sensitive | contract | Empty array for the lower case form of an existing name (documented as an exact match, so this passes) | 06.03 Filter by first name in a different case |
| TC-065 | Combined name filter finds the booking | positive | Result contains filterBookingId | 06.04 Filter by first and last name together |
| TC-066 | Unknown name returns an empty array | negative | 200 with [] | 06.05 Filter by a name that does not exist |
| TC-067 | Date filter finds a booking created with that check-in date | positive | Result contains filterBookingId (OBS-13: it does not) | 06.06 Filter by check-in date |
| TC-068 | A malformed date filter is refused as a client error | negative | HTTP 400 (OBS-12: 500 Internal Server Error) | 06.07 Filter with a malformed date |

## 07 Contract and transport details

The parts of the response contract a client library depends on: content type, cache validators, the advertised method set, and head requests.

| ID | Test case | Type | Expected | Request |
| --- | --- | --- | --- | --- |
| TC-069 | Single booking is served as JSON | contract | application/json; charset=utf-8 | 07.01 JSON content type on a single booking |
| TC-070 | Single booking carries an ETag | contract | An ETag header is present | 07.01 JSON content type on a single booking |
| TC-071 | OPTIONS advertises GET and POST | contract | Allow header contains GET and POST | 07.02 OPTIONS on the booking collection |
| TC-072 | HEAD returns 200 with no body | positive | HTTP 200, empty body | 07.03 HEAD on a single booking |
| TC-073 | CORS headers are documented as present or absent | contract | Observation only: the header is currently absent (OBS-14) | 07.04 Cross-origin headers |

## 08 Cleanup

Deletes every booking this run created, so the shared demo service is left as it was found. Each request skips itself with a log line if the matching create never succeeded.

| ID | Test case | Type | Expected | Request |
| --- | --- | --- | --- | --- |
| TC-074 | Booking is removed or was never created | positive | 201 when it existed, 404 or 405 when it was already gone | 08.01 Delete the booking created in 03.01 |
| TC-075 | Booking is removed or was never created | positive | 201 when it existed, 404 or 405 when it was already gone | 08.02 Delete the invalid date probe |
| TC-076 | Booking is removed or was never created | positive | 201 when it existed, 404 or 405 when it was already gone | 08.03 Delete the wrong types probe |
| TC-077 | Booking is removed or was never created | positive | 201 when it existed, 404 or 405 when it was already gone | 08.04 Delete the negative price probe |
| TC-078 | Booking is removed or was never created | positive | 201 when it existed, 404 or 405 when it was already gone | 08.05 Delete the unknown field probe |
| TC-079 | Booking is removed or was never created | positive | 201 when it existed, 404 or 405 when it was already gone | 08.06 Delete the unicode name probe |
| TC-080 | Booking is removed or was never created | positive | 201 when it existed, 404 or 405 when it was already gone | 08.07 Delete the long name probe |
| TC-081 | Booking is removed or was never created | positive | 201 when it existed, 404 or 405 when it was already gone | 08.08 Delete the filter fixture |

## Manual cases

These need a clock, a second client or a load generator, so they are written down instead of automated.

| ID | Test case | Type | Expected | Why it is manual |
| --- | --- | --- | --- | --- |
| TC-082 | Token expires after ten minutes and is refused | negative | A PUT with a token older than ten minutes returns 403 | Needs a ten minute wait between two requests; not automatable in one run. |
| TC-083 | Two clients updating the same booking at once | race | Last write wins and no version check is offered | The API exposes no version or If-Match header, so a race cannot be set up deterministically. |
| TC-084 | Booking ids are not reused after a delete | contract | A new booking never takes the id of a deleted one | Needs a delete and a create under observation over time; ids are issued by a sequence. |
| TC-085 | Behaviour under concurrent load (100 parallel reads) | performance | No 5xx and p95 under one second | The shared demo service is not a load target; running this would be unfair to other users. |
| TC-086 | Response when the service is asleep | resilience | First request after idle is slower but still answers | The service is hosted on a free dyno; the cold start has to be caught when it happens. |
| TC-087 | Content negotiation for application/x-www-form-urlencoded on PUT | contract | The documented form encoded body is accepted | Documented in the reference but left out of the automated run to keep the collection to JSON. |
| TC-088 | XML request bodies on POST and PUT | contract | text/xml payloads are accepted as documented | Documented branch not covered by the automated run; a manual pass should confirm it. |
