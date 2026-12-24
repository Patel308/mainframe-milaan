# Rules for working on this project

Read `EBILL_MASTER_PROMPT.md` for the full specification and `README.md` for the commands.

- The owner is a trainee who must explain every line. Choose the simplest correct way.
- Business logic is COBOL. Python in `sim/` only runs JCL, translates maps and draws screens.
- `src/` stays in normal mainframe style. No PC paths there.
- Nothing past column 72. `build.sh` checks this.
- After changing anything: `bash build.sh && ./run.sh test`. Never say a test passed unless you ran it.
- Never claim anything was tested on a mainframe.
- Synthetic data only. No company names, employee IDs or real email addresses in any file or commit.
- Ask before pushing to GitHub or adding a feature that is not in the specification.

Lessons learned:
- A DB2 cursor in a program that commits must be `WITH HOLD`. Without it GixSQL closes the cursor twice at COMMIT and PostgreSQL turns the COMMIT into a rollback.
- SQL calls change `RETURN-CODE`, so set it last in the program.
- `EBBILL`, not `EBVALID`, checks for a reading lower than the previous one, because the previous reading is in DB2.
