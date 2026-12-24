# Defect and observation report - Restful Booker API

Fourteen observations from the run on **24 December 2026**, against `https://restful-booker.herokuapp.com`,
with Newman 6.2.3 on Node 22. Every one was reproduced at least twice by hand with `curl` and again by the
automated run, unless the entry says otherwise.

**How to read this file**

| Label | Meaning |
| --- | --- |
| Reproduced | I made the request myself and got this response. The status code and body quoted are what came back. |
| Documented | The published API reference states this, so it is behaviour to expect, not a bug. |
| Open question | I could not settle it from the outside, and I say so instead of guessing. |

The suite is written so that each of these shows up as a failing assertion whose message starts with its `OBS`
number. A failing test here is a finding, not a broken test: see the "expected failures" table in the README.

**Severity** is mine, from a client's point of view: High means a client can store or receive bad data, or
cannot tell success from failure. Low means it is awkward but harmless.

---

## Summary

| ID | Observation | Severity | Documented? |
| --- | --- | --- | --- |
| OBS-01 | Failed authentication answers **200** with `{"reason":"Bad credentials"}` | Medium | No failure shape is documented |
| OBS-02 | `GET /booking` returns every id in one response, no pagination | Medium | No pagination documented |
| OBS-03 | Error bodies are plain text while success bodies are JSON | Medium | Not documented |
| OBS-04 | An XML body is served as `Content-Type: text/html` | Low | Reference says XML is supported |
| OBS-05 | Missing required create fields answer **500** | High | Fields are marked required |
| OBS-06 | An invalid date is accepted and stored as `0NaN-aN-aN` | High | `checkin` is type Date |
| OBS-07 | Wrong types are coerced: `totalprice:"abc"` becomes `null`, `depositpaid:"yes"` becomes `true` | High | Types are Number and Boolean |
| OBS-08 | A negative `totalprice` is accepted | Medium | Type is Number, no range stated |
| OBS-09 | `PATCH` with `Content-Type: text/plain` answers 200 and silently drops the body | Medium | Not documented |
| OBS-10 | `DELETE` answers **201 Created** | Low | Documented as the default 201 response |
| OBS-11 | A second `DELETE` of the same booking answers **405**, not 404 | Medium | Not documented |
| OBS-12 | A malformed date in the filter answers **500** | High | Query takes a date |
| OBS-13 | The check-in date filter misses bookings created moments earlier | High | Filter documented as a date search |
| OBS-14 | No CORS headers, so a browser client cannot call the API | Low | Not documented |

---

## OBS-01 - Failed authentication answers 200

**Reproduced.** `POST /auth` with `{"username":"admin","password":"wrong"}` returns:

```
HTTP 200
{"reason":"Bad credentials"}
```

The published reference documents only a 200 success shape (`token`) and no error block at all, so a client
that checks the status code has no way to tell a real token from a refusal. Every other API a client talks to
returns 401 here, which makes this an easy place for a real integration to break: the code reads
`response.json().token`, gets `undefined`, and carries on.

**What the suite asserts:** TC-006 and TC-007. TC-006 passes (no token is issued). TC-007 records the status
code, and is the failing assertion.

**Suggested fix:** 401 for bad credentials, keeping the same body.

---

## OBS-02 - No pagination on the id list

**Reproduced.** `GET /booking` returned **2105** ids in a single 39 KB response in 428 ms. `?limit=3` is
ignored and still returns all 2105. No `limit`, `offset` or `page` parameter is documented.

Fine today. It is the first thing that breaks when a demo service grows, and a client has no way to page a
large result set without pulling all of it.

**What the suite asserts:** TC-010 to TC-012, with the count and response time logged.

---

## OBS-03 - Error bodies are plain text, success bodies are JSON

**Reproduced.**

```
GET /booking/999999        -> 404  text/plain  "Not Found"
PUT /booking/1 (partial)   -> 400  text/plain  "Bad Request"
POST /booking (missing)    -> 500  text/plain  "Internal Server Error"
```

Success responses are `application/json; charset=utf-8`. A client that parses every body as JSON throws on
every error path, which is exactly the path where the message matters most. It also means an error response
carries no machine-readable code, so a client cannot distinguish "not found" from "bad request" without
reading the status line.

**What the suite asserts:** TC-019 (failing), and the 404 cases TC-017, TC-018, TC-020 and TC-021 (passing).

---

## OBS-04 - XML body served as text/html

**Reproduced.** `GET /booking/{id}` with `Accept: application/xml` returns a well-formed XML document:

```
<?xml version='1.0'?>
<booking><firstname>Jim</firstname>...
```

with `Content-Type: text/html; charset=utf-8`. The reference says `Accept` can be `application/json` or
`application/xml`, so the body is right and the header is wrong. An XML parser keyed on content type will
refuse it.

**What the suite asserts:** TC-022 passes (the body is XML), TC-023 fails on the header.

---

## OBS-05 - Missing required fields answer 500

**Reproduced.** Every field in the create reference is marked required (`optional: false`). Sending a payload
that is missing them:

```
POST /booking   {"firstname":"Only a first name"}
HTTP 500   Internal Server Error
```

A missing field is a client mistake, so it belongs in the 4xx family with a message saying which field is
missing. A 500 says "the server broke", which is what a client's error handling and its monitoring will
report. This is the most likely finding to reach real users: any form that posts an incomplete body gets a
server error instead of a validation message.

Also reproduced with `{"firstname":null, ...}` and with `bookingdates` omitted entirely. All three give 500.

**What the suite asserts:** TC-030 (failing) and TC-031 (passing: no booking is created).

---

## OBS-06 - An invalid date is accepted and stored corrupted

**Reproduced.** `checkin` and `checkout` are documented as type Date. Sending `dd/mm/yyyy`:

```
POST /booking   {"bookingdates":{"checkin":"31/12/2026","checkout":"01/01/2027"}}
HTTP 200
{"bookingid":3592,"booking":{...,"bookingdates":{"checkin":"0NaN-aN-aN","checkout":"0NaN-aN-aN"}}}
```

The API answers 200, stores the string `0NaN-aN-aN`, and returns it as though it were a date. Nothing
downstream can use that value: sorting, date ranges and any report built on the field break silently. The
same happens on `PUT` (TC-042 area) with `31/12/2026`.

This is the finding I would raise first, because the data is already wrong by the time anyone notices.

**What the suite asserts:** TC-032 (failing: expects 400) and TC-033 (failing: the stored value is not an ISO
date).

---

## OBS-07 - Wrong types are coerced instead of refused

**Reproduced.**

```
POST /booking  {"totalprice":"abc","depositpaid":"yes", ...}
HTTP 200
{..., "totalprice":null, "depositpaid":true}
```

`totalprice` is documented as Number and `depositpaid` as Boolean. A string price becomes `null` (so the
booking now has no price at all) and the string `"yes"` becomes `true` (so the client cannot tell what it
sent from what was stored). Neither is reported to the caller.

`PATCH {"lastname":null}` is also accepted and stores `null`, so a partial update can blank a required field.

**What the suite asserts:** TC-034 and TC-035 (both failing).

---

## OBS-08 - A negative price is accepted

**Reproduced.** `{"totalprice":-50}` returns 200 and stores `-50`.

The reference says Number and says nothing about a range, so this is not a contract violation; it is a
missing business rule. Worth a question to the product owner rather than a bug report, which is how it is
written here.

**What the suite asserts:** TC-036 (failing).

---

## OBS-09 - PATCH with the wrong content type answers 200 and drops the body

**Reproduced.** `PATCH /booking/{id}` with `Content-Type: text/plain` and a valid JSON body:

```
HTTP 200
{... unchanged booking ...}
```

The status says the update worked. The body was ignored and nothing changed. A client would log a success and
move on with stale data. Either parse it, or answer 415.

**What the suite asserts:** TC-051 (failing).

---

## OBS-10 - DELETE answers 201 Created

**Documented.** The reference lists "Default HTTP 201 response" for delete, so this is behaviour to expect,
not a defect. It is still worth writing down: 201 means "a resource was created", 204 or 200 is the usual
answer for a delete, and a client that branches on 201 meaning "created" will misread this response. TC-057
passes and records it.

---

## OBS-11 - A second DELETE answers 405, not 404

**Reproduced.**

```
DELETE /booking/{id}   -> 201
DELETE /booking/{id}   -> 405 Method Not Allowed
GET    /booking/{id}   -> 404
```

The resource is gone, so the second delete should be 404 like the GET. 405 says "this method is not allowed
on this resource at all", which contradicts the fact that the same method just worked. A retry loop that
treats 405 as "wrong verb, do not retry" and 404 as "already done" will behave differently from what the
service means.

**What the suite asserts:** TC-059 (failing). TC-058 (deleted booking reads as 404) passes.

---

## OBS-12 - A malformed date filter answers 500

**Reproduced.** `GET /booking?checkin=31-12-2026`:

```
HTTP 500   Internal Server Error
```

A query string the API cannot parse is a client error. A 500 here fills error dashboards with client typos.

**What the suite asserts:** TC-068 (failing).

---

## OBS-13 - The check-in date filter misses newly created bookings

**Reproduced, three times, in three separate runs.** A booking created with `checkin` `2027-04-10` was not
returned by `GET /booking?checkin=2027-04-10`, while the booking itself reads back fine:

```
POST /booking {"bookingdates":{"checkin":"2027-09-09","checkout":"2027-09-10"}}  -> bookingid 3872
GET  /booking/3872                                                               -> 200, checkin 2027-09-09
GET  /booking?checkin=2027-09-09                                                 -> [211, 3022, 3245]   (3872 absent)
```

Two different dates (`2027-04-10` and `2027-06-15`) returned the **identical** set `[211, 3022, 3245]`, which
suggests the filter is not reading the same data the create wrote. In one run a newly created id did appear
in the result, so it is not a clean "never indexed": it is unreliable, which is worse.

**Open question:** I could not prove the cause from outside. My best guess is a boot-time snapshot or an
index that is not updated on create. That is a guess and it is labelled as one; the reproducible part is the
table above.

**Why it matters:** a client that searches by date will not find bookings it just made, and will get a
plausible-looking wrong answer rather than an error.

**What the suite asserts:** TC-067 (failing). TC-063 to TC-066 (name filters) pass.

---

## OBS-14 - No CORS headers

**Reproduced.** No `Access-Control-Allow-Origin` on any response, and `OPTIONS /booking` returns
`Allow: GET, HEAD, POST` in `text/plain`. A browser page cannot call this API cross-origin at all. Recorded
as an observation, not a bug: a demo API has no reason to serve browsers. TC-073 logs the header state and
passes either way.

---

## Behaviour that is documented and working as designed

Worth listing, because these are the checks a reviewer might expect to fail and they do not:

- `POST /booking` returns **200** with the new `bookingid` and echoes the payload (TC-024 to TC-027).
- Every field of `PUT` is required, so a partial `PUT` answers **400** while the same body on `PATCH` answers
  200 (TC-043, TC-047).
- `PUT`, `PATCH` and `DELETE` without a token answer **403**, and a token sent as `Authorization: Bearer` is
  refused too, because only a `token` cookie or Basic auth are documented (TC-052 to TC-055, TC-060, TC-061).
- Reads need no credentials at all (TC-009).
- Name filters are case sensitive and an unknown name returns `[]`, not an error (TC-064, TC-066).
- Unknown fields are ignored on create and on patch (TC-037, TC-050).
- Arabic names round-trip unchanged (TC-039).
- A 500 character name is stored without truncation (TC-040).
- `/ping` answers 201 with the body `Created` (TC-001, TC-002).

## What I did not test, and why

- **Token expiry.** The token lasts ten minutes; TC-082 is written and left manual.
- **Concurrency.** No version field or `If-Match` support, so a lost-update race cannot be set up
  deterministically (TC-083).
- **Load.** It is a shared free-tier demo; hammering it would spoil it for other people (TC-085).
- **XML and form-encoded request bodies.** Documented, left out of the automated run to keep the collection
  to JSON (TC-087, TC-088).
- **Rate limiting.** None documented, none observed in roughly 300 requests across the session.
