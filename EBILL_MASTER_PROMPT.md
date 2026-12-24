# Electricity Bill System: Master Prompt for Claude Code

Build a small, easy-to-explain mainframe-style project that runs **only on my PC**. I am a mainframe trainee. I must be able to explain every line, so choose the simplest correct way and keep programs short.

There is no mainframe in this project for now. Never connect to one, and never claim anything was tested on one.

## 1. What it does

1. Staff add and view customers on a screen.
2. A file of meter readings arrives every month.
3. A monthly job checks the readings, calculates bills and prints a report.
4. Staff look up a bill and record the payment on a screen.

## 2. What we use

| Mainframe part | On my PC |
|---|---|
| COBOL | GnuCOBOL |
| JCL | Real JCL files, run by a small Python runner we write |
| VSAM KSDS | GnuCOBOL indexed file |
| DB2 with `EXEC SQL` | PostgreSQL through the GixSQL precompiler |
| CICS and BMS | Simulator in the starter files, already working |
| GDG | Numbered files such as `G0001V00`, managed by the runner |

**Use the files in `starter/`.** They hold a tested screen simulator (`sim/`), three sample maps and three sample programs (`src/`). They run real `EXEC CICS` code. Extend them; do not rewrite them. `sim/term.py` is the terminal: Enter submits, 3 means PF3.

Rules for the split:
- All business logic is COBOL. Python only runs JCL, translates maps and draws screens.
- COBOL, JCL and BMS in `src/` stay in normal mainframe style, with no PC paths in them.

## 3. Folders

```text
~/ebill/
├── CLAUDE.md, README.md, build.sh, run.sh
├── src/      cobol, bms, jcl, sql
├── cpy/      copybooks
├── sim/      screen simulator and JCL runner
├── data/     input files
├── tests/
└── gen/ load/ run/ spool/     created by the build, not in Git
```

## 4. Data

**Customer master `CUSTMAST` (KSDS, 80 bytes, key = customer number)**
Number X(6), name X(30), type X(1) `D` domestic or `C` commercial, status X(1) `A` active or `I` inactive, starting reading 9(7), filler X(35).

**Reading file (sequential, 80 bytes)**
Customer number X(6), month X(7) as `2027-01`, reading X(7), filler X(60).

**DB2 tables**

| Table | Columns |
|---|---|
| `TARIFF` | CUST_TYPE, SLAB_NO, UNITS_UPTO, RATE, FIXED_CHARGE. Key: type + slab |
| `BILL` | CUST_NO, BILL_MONTH, PREV_READING, CURR_READING, UNITS, ENERGY_CHARGE, FIXED_CHARGE, LATE_FEE, AMOUNT, BILL_DATE, DUE_DATE, BILL_STATUS (`U` unpaid, `P` paid), HIGH_FLAG. Key: customer + month |
| `PAYMENT` | CUST_NO, BILL_MONTH, PAID_DATE, AMOUNT. Key: customer + month |

Money is `COMP-3` in COBOL and `DECIMAL` in DB2. Never floating point.

## 5. Billing rules (practice rates, not real ones)

| Type | First 100 units | Next 200 units | Above 300 units | Fixed |
|---|---|---|---|---|
| D | Rs 3 | Rs 5 | Rs 7 | Rs 50 |
| C | Rs 6 | Rs 8 | Rs 10 | Rs 100 |

- Units = current reading minus previous reading. Previous reading comes from the customer's latest earlier bill. If there is none, use the starting reading.
- Amount = energy charge + fixed charge + late fee.
- Due date = bill date + 15 days.
- Late fee: Rs 50 if the customer's previous bill is still unpaid and past its due date on this bill date.
- High usage flag `H`: units are more than double the previous bill's units, and the previous units were above zero.
- An unpaid old bill stays a separate bill. A payment always pays one full bill, oldest first.

**Reject the reading and list it in the report when:** customer not found, customer inactive, reading not numeric, wrong month, second reading for the same customer, or reading lower than the previous one.

**Running the same month twice must not create or change any bill.** Skip customers already billed for that month.

## 6. Programs

| Program | Job |
|---|---|
| `EBLOAD` | Loads starting customers into the KSDS |
| `EBVALID` | Checks sorted readings, writes good and rejected files |
| `EBCALC` | Subprogram: units and type in, charges out. No file or SQL code |
| `EBBILL` | Reads good readings, calls `EBCALC`, inserts bills |
| `EBRPT` | Prints the bill report, rejects and totals |
| `EBMENU` | Menu screen, transaction `EBMN` |
| `EBCUST` | Add and view customer, transaction `EBCU` |
| `EBPAY` | Show the oldest unpaid bill, PF5 to confirm payment, transaction `EBPY` |

The sample `EBPAY` pays immediately. Change it to **show first, then confirm with PF5**.

**Job `EBMONTH`:** delete old work files (IDCAMS) -> SORT by customer -> `EBVALID` -> `EBBILL` through IKJEFT01 -> `EBRPT` -> copy readings to a GDG (IEBGENER). The month and bill date come from a `DD *` card.

Return codes: 0 all good, 4 some readings rejected, 8 or more is a failure and stops the job.

**The JCL runner supports only what we use:** JOB, EXEC PGM, one PROC with symbolic parameters, DD with DSN, DISP, SYSOUT, `DD *`, DUMMY, COND, IF/THEN/ENDIF, GDG `(0)` and `(+1)`, and the programs IDCAMS, SORT, IEBGENER, IEFBR14, IKJEFT01. Anything else gives a clear error. It prints each step's return code and saves the output in `spool/`.

## 7. Test data and expected answers

| Customer | Type | Status | Start | Jan reading | Feb reading |
|---|---|---|---|---|---|
| 100001 | D | A | 1000 | 1250 (sent twice) | 1330 |
| 100002 | D | A | 500 | 600 | 900 |
| 100003 | C | A | 2000 | 2400 | 2800 |
| 100004 | D | A | 0 | 0 | 101 |
| 100005 | D | A | 800 | 750 | 850 |
| 100006 | D | I | 100 | 200 | none |
| 100007 | D | A | 300 | ABCDE | 801 |
| 999999 | not a customer | | | 100 | none |

January bill date is 2027-01-31, February is 2027-02-28. After January, everyone billed pays **except 100002**.

| Customer | January bill | February bill |
|---|---|---|
| 100001 | 250 units, Rs 1,100 | 80 units, Rs 290 |
| 100002 | 100 units, Rs 350 | 300 units, Rs 1,400 with late fee, flag H |
| 100003 | 400 units, Rs 3,300 | 400 units, Rs 3,300 |
| 100004 | 0 units, Rs 50 | 101 units, Rs 355 |
| 100005 | rejected, lower | 50 units, Rs 200 |
| 100006 | rejected, inactive | none |
| 100007 | rejected, not numeric | 501 units, Rs 2,757 |
| **Total** | **4 bills, 750 units, Rs 4,800, 5 rejects** | **6 bills, 1,432 units, Rs 8,302, 0 rejects** |

After February the unpaid total is Rs 8,652.

## 8. Setup on my PC

Windows 11, 8 GB RAM, WSL2 ready, no Ubuntu yet. I install Ubuntu myself with `wsl --install -d Ubuntu-24.04`. If memory is tight, suggest a `.wslconfig` with `memory=3GB`. Keep the project in `~/ebill` inside Ubuntu.

```bash
sudo apt-get update
sudo apt-get install -y gnucobol3 postgresql libpq-dev unixodbc-dev libspdlog-dev \
  autoconf automake libtool bison flex pkg-config build-essential git python3-pytest

mkdir -p ~/build && cd ~/build
git clone https://github.com/mridoni/gixsql && cd gixsql
git checkout 69e26719ecaca2c31bdf91d7add270b1c0ce2286
# fixes a bug with COMP numbers on PostgreSQL
sed -i 's/CBL_FIELD_IS_BINARY(paramFlags\[i\]) ? 1 : 0/0/' runtime/libgixsql-pgsql/DbInterfacePGSQL.cpp
touch extra_files.mk && autoreconf -if
./configure CXXFLAGS="-O2 -include cstdint" --disable-mysql --disable-oracle --prefix=/opt/gixsql
make -j2 && sudo make install
```

Create a PostgreSQL user and database, both named `ebill`, with a random password kept only in a git-ignored `.env`. The programs read:
- `EB_DSN=pgsql://localhost:5432/ebill?autocommit=off` (`autocommit=off` is required)
- `EB_AUTH=ebill.<password>`

Start PostgreSQL with `sudo service postgresql start` if it is not running.

## 9. COBOL rules already learned the hard way

1. Nothing past column 72, in COBOL or BMS. A BMS continuation `X` sits exactly in column 72.
2. Check FILE STATUS after every OPEN. A missing file once caused an endless loop.
3. At end of file, never move HIGH-VALUES into the file record. Use a working-storage flag.
4. Declare cursors in WORKING-STORAGE, `WITH HOLD` if you commit inside the loop.
5. Use `CAST(:X AS DATE)` for dates.
6. Check `SQLSTATE` (`00000` ok, `02000` not found), not raw SQLCODE numbers.
7. Do not use a duplicate-key error as normal flow, and do not use `SQLERRD(3)`.
8. In screen programs use SYNCPOINT, not `EXEC SQL COMMIT`.

## 10. Build in five steps

Do **one step at a time**. After each: run it, show me the real output, explain each program in simple words with one likely viva question and its answer, commit locally, then **stop and wait for me**.

| Step | Build | Done when |
|---|---|---|
| 1. Setup | Tools, folders, starter files | The starter builds and `python3 sim/term.py` shows the menu |
| 2. Customers and calculation | `EBLOAD`, `EBCALC` | Customers load. `EBCALC` is right for 0, 100, 101, 300, 301 and 501 units, both types |
| 3. Monthly job | `EBVALID`, `EBBILL`, `EBRPT`, JCL runner, `EBMONTH` | January and February match section 7. Running a month twice changes nothing. Mark January bills paid with SQL until step 4 |
| 4. Screens | Finish `EBMENU`, `EBCUST`, `EBPAY` | Add, view, duplicate customer, not found, pay, cancel and pay-twice are tested |
| 5. Demo | README, 5-minute demo script, syllabus table | I can run the full demo from a clean start |

## 11. How to behave

- Ask before installing anything, using sudo, deleting files outside `gen load run spool`, or pushing to GitHub.
- Synthetic data only. No company names, employee IDs or training user IDs in any file.
- Never say a test passed unless you ran it.
- Do not add features I did not ask for. If the same fix fails twice, stop and show me.

## 12. Start now

Do **Step 1 only**. Check what is already installed, show me the commands you want to run, and wait for my yes.
