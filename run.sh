#!/bin/bash
# The one command for daily use. See the list at the bottom.
set -e
cd "$(dirname "$0")"
[ -f .env ] || { echo "No .env file. Run: bash setup.sh"; exit 1; }
source .env
db() { PGPASSWORD="${EB_AUTH#*.}" PGOPTIONS='-c client_min_messages=warning' psql -h localhost -U ebill -d ebill -v ON_ERROR_STOP=1 "$@"; }
mkdir -p run spool

case "$1" in
  init)      # clean start: empty tables, tariff, customers
    db -q -f sim/drop.sql -f src/sql/EBTABLES.sql -f src/sql/EBTARIFF.sql
    python3 sim/jclrun.py upload data/customers.txt EBILL.CUSTOMER.INPUT
    python3 sim/jclrun.py submit src/jcl/EBINIT.jcl ;;
  month)     # run.sh month 2027-01 2027-01-31
    [[ "$2" =~ ^[0-9]{4}-[0-9]{2}$ && "$3" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || { echo "Use: ./run.sh month 2027-01 2027-01-31"; exit 2; }
    [ -f "data/readings-$2.txt" ] || { echo "data/readings-$2.txt not found"; exit 2; }
    python3 sim/jclrun.py upload "data/readings-$2.txt" EBILL.READING.INPUT
    sed -E "s/^[0-9]{4}-[0-9]{2} [0-9]{4}-[0-9]{2}-[0-9]{2}$/$2 $3/" src/jcl/EBMONTH.jcl > run/EBMONTH.jcl
    python3 sim/jclrun.py submit run/EBMONTH.jcl ;;
  report)    # show the newest bill report
    ls spool/JOB*/*.REPORT1.txt 2>/dev/null | tail -1 | xargs -r cat ;;
  online)    # run.sh online 2027-02-05 (the date is optional)
    SIM_DATE="$2" python3 sim/term.py ;;
  bills)     # list all bills
    db -c "SELECT CUST_NO, BILL_MONTH, UNITS, AMOUNT, LATE_FEE, DUE_DATE, BILL_STATUS, HIGH_FLAG FROM BILL ORDER BY 2, 1" ;;
  payments)
    db -c "SELECT * FROM PAYMENT ORDER BY 2, 1" ;;
  test)      # runs every test. This clears the practice data
    python3 -m pytest -q tests ;;
  *)
    echo "./run.sh init                       clean start with 7 customers"
    echo "./run.sh month 2027-01 2027-01-31   monthly billing job"
    echo "./run.sh report                     show the newest report"
    echo "./run.sh online 2027-02-05          screens, using this date as today"
    echo "./run.sh bills | payments           show the tables"
    echo "./run.sh test                       run all tests (clears the data)" ;;
esac
