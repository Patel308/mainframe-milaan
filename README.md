# Electricity Bill System

[![Build and test](https://github.com/Patel308/mainframe-milaan/actions/workflows/test.yml/badge.svg)](https://github.com/Patel308/mainframe-milaan/actions/workflows/test.yml)

A mainframe-style practice project in COBOL, JCL, VSAM, DB2 SQL and CICS.

> **This is a simulation.** It runs on Ubuntu, not on a mainframe, and has never been tested on one. All customers and rates are made up.

## What it does

1. Staff add and view customers on a screen.
2. A monthly job checks the meter readings, calculates the bills and prints a report.
3. Staff look up the oldest unpaid bill and record the payment.

```mermaid
flowchart LR
  R[Meter readings] --> S[SORT] --> V[EBVALID] --> B[EBBILL] --> P[EBRPT] --> O[Bill report]
  K[(CUSTMAST KSDS)] --> V
  V -- rejects --> P
  B <--> D[(DB2: TARIFF, BILL, PAYMENT)]
  B -- calls --> C[EBCALC]
  R --> G[(GDG archive)]
  T[Screens] --> K
  T --> D
```

## Run it in the browser, with nothing on your PC

1. On the GitHub page choose **Code > Codespaces > Create codespace on main**.
2. Wait until the terminal shows `Build finished`. The first start takes several minutes because it installs the tools.
3. Type:

```bash
./run.sh init                       # clean start with 7 customers
./run.sh month 2027-01 2027-01-31   # January billing
./run.sh report                     # the bill report
./run.sh online 2027-02-05          # the screens
```

Stop the codespace when you finish, so it does not use up your free hours. On any other Ubuntu 24.04 cloud machine, run `bash setup.sh` and then `bash build.sh` first.

| Command | What it does |
|---|---|
| `./run.sh init` | Clean start: empty tables, tariff, customers |
| `./run.sh month MONTH DATE` | Runs the job `EBMONTH` |
| `./run.sh report` | Shows the newest bill report |
| `./run.sh online DATE` | Opens the screens and uses DATE as today |
| `./run.sh bills` or `payments` | Lists a table |
| `./run.sh test` | Runs every test. It clears the practice data |

## Where things are

| Folder | Contents |
|---|---|
| `src/cobol` | The 8 programs |
| `src/jcl`, `src/proc`, `src/cntl` | Jobs, the procedure `EBDB2`, and its control members |
| `src/bms`, `src/sql` | Screen maps and DB2 tables |
| `cpy` | Copybooks (record layouts) |
| `sim` | PC only: JCL runner, screen simulator, database launcher |
| `tests` | Automated tests, run by GitHub on every push |
| `docs` | [Demo script](docs/DEMO.md), [viva notes](docs/VIVA.md), [syllabus table](docs/SYLLABUS.md) |

## What is real and what is simulated

| Part | Here | On a mainframe |
|---|---|---|
| COBOL | GnuCOBOL | Enterprise COBOL |
| JCL | `sim/jclrun.py`, only the features this project uses | JES2 |
| VSAM KSDS | GnuCOBOL indexed file | VSAM |
| DB2 | PostgreSQL through GixSQL | Db2 for z/OS |
| CICS and BMS | Small translator, one new process per screen | CICS TS |
| GDG | Numbered files, `G0001V00` | GDG in the catalog |

## Return codes of the monthly job

| Code | Meaning |
|---|---|
| 0 | All readings billed, or already billed earlier |
| 4 | Finished, some readings rejected. See the report |
| 8 or more | Failed. Later steps do not run and no bills are saved |

Running the same month again is safe: customers already billed are skipped.
