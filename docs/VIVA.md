# Viva notes

## Each program in simple words

| Program | What it does | Likely question | Answer |
|---|---|---|---|
| `EBLOAD` | Copies the starting customers into the KSDS | Why must the input be sorted? | It writes the KSDS in sequential mode, so keys must go up. A wrong order gives file status 21. |
| `EBCALC` | Splits the units into slabs and returns the charges | Why is it a subprogram? | It has no files and no SQL, so I can test the calculation alone. |
| `EBVALID` | Checks each reading and writes a good file and a reject file | How do you find the second reading for a customer? | The file is sorted, so repeats are next to each other. I compare with the last good customer. |
| `EBBILL` | Finds the previous reading, calculates and inserts the bill | What happens if you run it twice? | It first checks if the bill exists for that customer and month. If so, it skips it. |
| `EBRPT` | Prints bills, rejects and totals | Why use a cursor? | The query returns many rows, and COBOL handles one row at a time. |
| `EBMENU` | Shows the menu and goes to the chosen program | LINK or XCTL? | XCTL. Control does not need to come back to the menu program. |
| `EBCUST` | Views or adds a customer | How do you stop duplicates? | CICS returns DUPREC when the key is already in the KSDS. |
| `EBPAY` | Shows the oldest unpaid bill, pays it on PF5 | How does it remember the bill between screens? | The customer and month are kept in the COMMAREA. |

## Other common questions

**What does `COND=(4,LT)` mean?**
Skip this step if 4 is less than the return code of an earlier step. So the step runs only if all codes are 4 or less.

**What is pseudo-conversational?**
The program ends after sending a screen. When the user presses a key, CICS starts it again with the COMMAREA. No memory is held while the user is thinking.

**Why is money COMP-3 and DECIMAL?**
They store exact decimals. Floating point can lose paise.

**Why does `EBBILL` commit only once at the end?**
If it fails, no bill is saved, and I can run the job again. For millions of bills I would commit every few hundred rows.

**What if two people pay the same bill?**
`EBPAY` checks the status again on PF5. The primary key on `PAYMENT` also blocks a second payment.

**Why is the tariff cursor `WITH HOLD`?**
It keeps the cursor valid across a COMMIT. Here the PC precompiler also needs it, because otherwise the COMMIT failed silently and the bills were lost.

**Work out one bill: domestic, 250 units.**
100 x 3 = 300, and 150 x 5 = 750. That is 1,050, plus fixed 50 = Rs 1,100.

**When is the late fee added?**
When the latest earlier bill is still unpaid and its due date is before the new bill date. Customer 100002: due 15 February, billed 28 February, so Rs 50.

**Has it run on a mainframe?**
No. The COBOL, JCL, BMS and SQL are in mainframe style, but it runs on a simulation. Moving it would need a real compile, a DB2 bind and testing.
