# Demo, about 5 minutes

Before you start, run `./run.sh init` once and make the terminal at least 80 columns wide.

| Time | Do | Say |
|---|---|---|
| 0:00 | Show the diagram in `README.md` | "Readings come in every month. The job checks them, bills them and prints a report. Staff use screens for customers and payments. It is a simulation on Linux." |
| 0:30 | `./run.sh month 2027-01 2027-01-31` | "Each line is a job step with its return code. The job ends with 4, because some readings were rejected. That is normal." |
| 1:15 | `./run.sh report` | "4 bills, 750 units, Rs 4,800. 5 readings were rejected, each with a reason." |
| 2:00 | Run the January command again, then `./run.sh bills` | "Running it twice changes nothing. Customers already billed are skipped." |
| 2:30 | `./run.sh online 2027-02-05` | "This is a CICS-style screen. The program ends after every screen." |
| | Option `1`, customer `100001`, Enter | "The customer comes from the VSAM file." |
| | `3` for the menu, option `2`, customer `100001`, Enter | "It shows the oldest unpaid bill, Rs 1,100. Nothing is paid yet." |
| | Key `5` | "PF5 confirms. The payment and the bill status are saved together." |
| | Pay `100003` and `100004` the same way, leave `100002` unpaid, then `3` twice | "Customer 100002 does not pay." |
| 4:00 | `./run.sh month 2027-02 2027-02-28`, then `./run.sh report` | "6 bills, Rs 8,302. Customer 100002 has a Rs 50 late fee, and the flag H because usage more than doubled. The total unpaid is Rs 8,652." |

The terminal asks for each field first. Press Enter to leave a field empty.
At the `Key` prompt, press Enter alone for Enter, or type `3` for PF3, `5` for PF5, `12` for PF12.

If something goes wrong, run `./run.sh init` and start again. It takes a few seconds.
