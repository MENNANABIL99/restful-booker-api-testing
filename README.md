# Restful Booker - API testing portfolio

A Postman test suite for the [Restful Booker API](https://restful-booker.herokuapp.com/apidoc/index.html),
built as a portfolio piece for API testing work. It covers authentication, the full booking lifecycle
(create, read, update, patch, delete), the query surface, the error families a client actually hits, and a set
of probes where the reference does not settle the answer. Every check carries a test case ID, and every ID is
written down in [`docs/test-cases.md`](docs/test-cases.md), so a failed assertion points back at a written
case instead of at a cryptic message.

**It runs in two minutes, with no account, no API key and no payment.** That is the point of choosing this
API: the token it needs comes from the demo credentials the vendor publishes, and reads need no credentials
at all. Nothing has to be signed up for before the first run.

| | |
| --- | --- |
| Requests in the collection | 57, in 8 folders |
| Automated assertions | 83 |
| Written test cases | 88 (81 automated, 7 manual) |
| Observations written up | 14 in [`docs/defect-report.md`](docs/defect-report.md) |
| Assertions that fail on purpose | 12, each one mapped to an observation |
| Checks you can run without Postman | 13, in `scripts/no-credentials-checks.sh` |

## Why this API

The first version of this project was a Spotify Web API suite. It is a better known API, but since February
2026 Spotify only lets a **Premium** account create a developer app, so anyone reading the repo could not
actually run it. A portfolio suite nobody can execute is a screenshot, not evidence.

Restful Booker is the opposite: a public demo API with a documented reference, a real token flow, real
authorisation failures, and a full CRUD lifecycle to test. You can clone this, run one command, and watch it
work.

Two honest notes about the trade-off:

- The token comes from credentials the vendor publishes (`admin` / `password123`), so this suite tests
  **token handling and authorisation failure**, not secret management. The reference documents a `token`
  cookie and Basic auth, which is exactly what the auth-negative cases exercise.
- It is a shared demo service, so other people's runs create and delete bookings while yours is running. The
  suite therefore never depends on seed data: it creates the records it needs, captures their ids, and deletes
  them again at the end.

To point the same suite at a real vendor API, change `baseUrl` and replace request `01.02` with that vendor's
key or token request. The rest of the design carries over unchanged.

## What it demonstrates

- **A full lifecycle, not isolated calls.** Create, read back, update with `PUT`, patch one field, delete, and
  prove the delete worked. Run the collection in order and no id is ever hard-coded: `02.01` captures a real
  booking id, `03.01` captures the one it created, and the update and delete requests use them.
- **Two update verbs with two different contracts.** `PUT` requires every field, `PATCH` accepts one. The suite
  proves the API keeps those apart, and that a refused `PUT` changes nothing.
- **Authorisation tested from the outside in.** No credentials, an unissued token, a `Bearer` token where the
  docs say cookie or Basic auth, and the happy path with both supported schemes.
- **Negative testing with a purpose.** A well-formed id that does not exist must be 404; a malformed date must
  be a client error; a body missing required fields must not be a 500. Where the API gets that wrong, the
  failing assertion names the observation.
- **Contract checks.** Field types, ISO date formats, content type with charset, `ETag`, the `Allow` header,
  and the XML branch the reference documents.
- **Honest reporting.** [`docs/defect-report.md`](docs/defect-report.md) separates what was reproduced on the
  live API from what is documented behaviour, says which findings are a contract violation and which are a
  missing business rule, and lists the questions it could not answer from outside.
- **Cleanup.** Folder 08 deletes every booking the run created, so the shared service is left as it was found.

## What's in this repo

```
restful-booker-api-testing/
├── postman/
│   ├── Restful-Booker-API-Testing.postman_collection.json   # the suite
│   └── Restful-Booker.postman_environment.json              # one variable, no secrets
├── docs/
│   ├── test-cases.md                                        # the written cases, 88 of them
│   ├── test-cases.csv                                       # the same table for a spreadsheet or a test tool
│   └── defect-report.md                                     # 14 observations with evidence
├── scripts/
│   └── no-credentials-checks.sh                             # 13 checks with curl, no Postman needed
├── tests/
│   ├── package.json                                         # Newman runner
│   ├── run-tests.sh                                         # one command, report out
│   └── summary.js                                           # sorts known findings from real regressions
└── .github/workflows/api-tests.yml                          # optional CI
```

## Before you start

You need one thing: **Node.js 18 or newer** for the command-line runner, or **Postman** if you prefer to run
it by hand. There is nothing to sign up for, no key to paste, and no paid tier anywhere in this project.

## Run it

### Option 1 - the command line, one command

```bash
cd tests
./run-tests.sh
```

The script installs Newman the first time (about a minute), runs the collection against the live API, writes
`tests/reports/newman-report.json`, then prints a summary that separates the 12 expected findings from any
unexpected failure. If something fails that is not a known observation, it exits non-zero.

Plain Newman, if you would rather run it yourself:

```bash
cd tests
npm install
npm test
```

### Option 2 - Postman, by hand

1. **Import** both files from `postman/`.
2. Pick the environment `Restful Booker - Demo (no secrets)` in the selector at the top right.
3. Open request **01.02 Create token - valid credentials** and hit **Send**. A 200 with a `token` in the body
   means you are set; the request stores it for the rest of the collection.
4. Open the collection and click **Run**. Run the folders **in order**: `01.02` stores the token, `02.01`
   stores a booking id, and everything after that uses them.

To run a single folder, use **Run folder** on that folder. The update and delete folders need the ids that
earlier folders capture, so a folder run on its own will report those checks as failing.

### Option 3 - no Postman, no Node

```bash
./scripts/no-credentials-checks.sh
```

Thirteen checks with `curl` and `grep` only: the service is up, reads work with no credentials, and every
write is refused with 403. It creates nothing and deletes nothing.

## The 12 assertions that fail on purpose

The API has real defects. The suite asserts the behaviour a client should be able to rely on, so those
assertions fail, and each failure message starts with the observation number that explains it:

| Failing case | Observation |
| --- | --- |
| TC-019 error body is not JSON | OBS-03 |
| TC-023 XML served as `text/html` | OBS-04 |
| TC-030 missing required fields give 500 | OBS-05 |
| TC-032, TC-033 an invalid date is accepted and stored as `0NaN-aN-aN` | OBS-06 |
| TC-034, TC-035 wrong types are coerced instead of refused | OBS-07 |
| TC-036 a negative price is accepted | OBS-08 |
| TC-051 `PATCH` with `text/plain` answers 200 and drops the body | OBS-09 |
| TC-059 a second `DELETE` answers 405, not 404 | OBS-11 |
| TC-067 the date filter misses newly created bookings | OBS-13 |
| TC-068 a malformed date filter gives 500 | OBS-12 |

That is deliberate, and it is the difference between a suite that proves something and a suite that is green.
If you want a clean run for a demo, the assertions are one line each and the expected value is in the message:
change the expectation to the current behaviour and the run is green, at the cost of hiding the finding. I
would rather leave them red and keep the report.

## Notes and limits

- **The token lasts ten minutes.** The collection runs in about ten seconds, so this only matters if you
  pause halfway through a manual run: start again from `01.02` and the writes will pass.
- **The service sleeps when idle.** It is on a free host, so the first request after a quiet spell can take a
  few seconds. Every request has a 15 second timeout.
- **Other people use this API.** A booking you created can be deleted by someone else mid-run. The suite keeps
  each record's life short for that reason.
- **The reference documents XML and form-encoded request bodies**; the automated run covers JSON, and the XML
  and form-encoded branches are written up as manual cases (TC-087, TC-088).
- **Nothing in this repo is a secret.** The environment file holds one variable, `baseUrl`.

## Where to look next

- [`docs/test-cases.md`](docs/test-cases.md) - every case, with its type and expected result.
- [`docs/defect-report.md`](docs/defect-report.md) - the 14 observations, with the requests and responses.
- `scripts/no-credentials-checks.sh` - the fastest way to see the API behave.
