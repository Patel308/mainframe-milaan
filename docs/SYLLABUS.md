# Syllabus table

| Topic | Where to look |
|---|---|
| JCL: JOB, EXEC, DD, DISP, `DD *`, DUMMY, SYSOUT | `src/jcl/EBMONTH.jcl` |
| JCL: COND and IF/THEN/ENDIF | `EBMONTH`: `COND=(0,NE)`, `COND=(4,LT)`, `OKVALID`, `OKBILL` |
| JCL: procedure with a symbolic parameter | `src/proc/EBDB2.jcl`, `&MEMBER` |
| Utilities: IDCAMS, SORT, IEBGENER, IKJEFT01 | `EBINIT`, `EBMONTH`, `EBDB2` |
| GDG | Defined in `EBINIT`, `(+1)` in step `ARCHIVE` |
| COBOL: divisions, PERFORM, EVALUATE, level 88, COPY | Every program |
| COBOL: OCCURS, INDEXED BY, PERFORM VARYING | Tariff table, `cpy/EBTARR.cpy` and `EBCALC` |
| COBOL: REDEFINES, STRING, date functions | `EBBILL`, paragraph `1100-SET-DATES` |
| COBOL: CALL and LINKAGE SECTION | `EBBILL` calls `EBCALC` |
| COBOL: COMP-3 for money, edited fields for printing | `EBCALC`, `EBRPT` |
| Sequential files, OPEN EXTEND | `EBVALID` writes the rejects, `EBBILL` adds to them |
| VSAM KSDS: load, random read, add | `EBLOAD`, `EBVALID`, `EBCUST` |
| DB2: tables, keys, constraints | `src/sql/EBTABLES.sql` |
| DB2: cursor, SELECT INTO, INSERT, UPDATE, SUM | `EBBILL`, `EBRPT`, `EBPAY` |
| DB2: COMMIT, ROLLBACK, SQLSTATE | `EBBILL`, paragraphs `8000`, `9000`, `9900` |
| CICS: BMS maps, SEND, RECEIVE, RETURN TRANSID | `src/bms`, all screen programs |
| CICS: COMMAREA, EIBCALEN, EIBAID, XCTL, RESP | `EBMENU`, `EBCUST`, `EBPAY` |
| CICS: READ, WRITE, SYNCPOINT, ROLLBACK, ASKTIME, FORMATTIME | `EBCUST`, `EBPAY` |
