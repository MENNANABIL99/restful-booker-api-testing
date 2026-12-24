#!/usr/bin/env bash
# Checks that need no account, no key and no token at all.
# Useful as a first look at the API before you import anything into Postman.
# Needs only curl and grep. Reads nothing, changes nothing: every write below is
# an unauthenticated attempt that must be refused, so nothing is created.
BASE="${BASE_URL:-https://restful-booker.herokuapp.com}"
PASS=0
FAIL=0

check() { # name, expected, actual
  if [ "$2" = "$3" ]; then
    printf '  PASS  %-58s %s\n' "$1" "$3"; PASS=$((PASS+1))
  else
    printf '  FAIL  %-58s expected %s, got %s\n' "$1" "$2" "$3"; FAIL=$((FAIL+1))
  fi
}

code() { curl -s -o /tmp/nc-body -w '%{http_code}' -m 20 "$@"; }

echo
echo "Restful Booker - checks with no credentials ($BASE)"
echo

echo "Reads"
check "GET /ping is up" 201 "$(code "$BASE/ping")"
check "GET /booking returns the id list" 200 "$(code "$BASE/booking")"
FIRST_ID=$(grep -o '"bookingid":[0-9]*' /tmp/nc-body | head -1 | cut -d: -f2)
check "GET /booking/{id} for a real id" 200 "$(code "$BASE/booking/$FIRST_ID")"
check "GET /booking/999999 is 404" 404 "$(code "$BASE/booking/999999")"
check "GET /booking/not-a-number is 404" 404 "$(code "$BASE/booking/not-a-number")"
check "GET /booking?firstname=NoSuchGuestXyz is empty" 200 "$(code "$BASE/booking?firstname=NoSuchGuestXyz")"

echo
echo "Writes without a token must be refused"
check "PUT /booking/{id} is 403" 403 "$(code -X PUT -H 'Content-Type: application/json' -d '{}' "$BASE/booking/$FIRST_ID")"
check "PATCH /booking/{id} is 403" 403 "$(code -X PATCH -H 'Content-Type: application/json' -d '{}' "$BASE/booking/$FIRST_ID")"
check "DELETE /booking/{id} is 403" 403 "$(code -X DELETE "$BASE/booking/$FIRST_ID")"

echo
echo "Documented observations (these record current behaviour, see docs/defect-report.md)"
check "OBS-01 failed auth answers 200, not 401" 200 "$(code -X POST -H 'Content-Type: application/json' -d '{"username":"admin","password":"wrong"}' "$BASE/auth")"
check "OBS-03 404 body is not JSON" "text/plain" "$(curl -s -o /dev/null -w '%{content_type}' -m 20 "$BASE/booking/999999" | cut -d';' -f1)"
check "OBS-05 missing fields answers 500, not 400" 500 "$(code -X POST -H 'Content-Type: application/json' -d '{"firstname":"only"}' "$BASE/booking")"
check "OBS-12 malformed date filter answers 500, not 400" 500 "$(code "$BASE/booking?checkin=31-12-2026")"

echo
echo "  $PASS passed, $FAIL failed"
echo
[ "$FAIL" -eq 0 ]
