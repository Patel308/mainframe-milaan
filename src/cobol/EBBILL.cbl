      *****************************************************************
      * PROGRAM : EBBILL
      * PURPOSE : CREATE ONE BILL FOR EVERY GOOD READING
      * INPUT   : DATECARD  BILLING MONTH AND BILL DATE
      *           GOODIN    GOOD READINGS FROM EBVALID
      *           DB2       TARIFF, BILL
      * OUTPUT  : DB2       BILL (NEW ROWS ONLY)
      *           REJOUT    REJECTS ARE ADDED AT THE END OF THE FILE
      * CALLS   : EBCALC
      * RETURNS : 0 ALL GOOD, 4 SOME REJECTED, 12 FILE OR SQL ERROR
      * RERUN   : A CUSTOMER ALREADY BILLED FOR THE MONTH IS SKIPPED.
      *           ALL BILLS ARE COMMITTED TOGETHER AT THE END, SO A
      *           FAILED RUN LEAVES NOTHING BEHIND.
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EBBILL.
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT CARD-FILE ASSIGN TO DATECARD
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS WS-CARD-FS.
           SELECT GOOD-FILE ASSIGN TO GOODIN
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS WS-GOOD-FS.
           SELECT REJ-FILE ASSIGN TO REJOUT
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS WS-REJ-FS.
       DATA DIVISION.
       FILE SECTION.
       FD  CARD-FILE
           RECORDING MODE IS F.
       COPY EBCARDR.
       FD  GOOD-FILE
           RECORDING MODE IS F.
       COPY EBGOODR.
       FD  REJ-FILE
           RECORDING MODE IS F.
       COPY EBREJR.
       WORKING-STORAGE SECTION.
           EXEC SQL INCLUDE SQLCA END-EXEC.
       COPY EBTARR.
       COPY EBCALCR.
      *    HOST VARIABLES
       01  HV-CUST-NO                 PIC X(06).
       01  HV-MONTH                   PIC X(07).
       01  HV-PREV-READING            PIC S9(09) COMP.
       01  HV-CURR-READING            PIC S9(09) COMP.
       01  HV-UNITS                   PIC S9(09) COMP.
       01  HV-ENERGY                  PIC S9(09)V99 COMP-3.
       01  HV-FIXED                   PIC S9(07)V99 COMP-3.
       01  HV-LATE-FEE                PIC S9(07)V99 COMP-3.
       01  HV-AMOUNT                  PIC S9(09)V99 COMP-3.
       01  HV-BILL-DATE               PIC X(10).
       01  HV-DUE-DATE                PIC X(10).
       01  HV-HIGH-FLAG               PIC X(01).
       01  HV-OLD-STATUS              PIC X(01).
       01  HV-OLD-DUE-DATE            PIC X(10).
       01  HV-OLD-UNITS               PIC S9(09) COMP.
       01  HV-TAR-TYPE                PIC X(01).
       01  HV-TAR-UPTO                PIC S9(09) COMP.
       01  HV-TAR-RATE                PIC S9(05)V99 COMP-3.
       01  HV-TAR-FIXED               PIC S9(07)V99 COMP-3.
      *    WITH HOLD IS NEEDED: WITHOUT IT THE PC PRECOMPILER CLOSES THE
      *    CURSOR AGAIN AT COMMIT, WHICH CANCELS ALL THE NEW BILLS
           EXEC SQL
               DECLARE TARCUR CURSOR WITH HOLD FOR
               SELECT CUST_TYPE, UNITS_UPTO, RATE, FIXED_CHARGE
                 FROM TARIFF
                ORDER BY CUST_TYPE, SLAB_NO
           END-EXEC.
      *    WORK FIELDS
       01  WS-CARD-FS                 PIC X(02).
       01  WS-GOOD-FS                 PIC X(02).
       01  WS-REJ-FS                  PIC X(02).
       01  WS-EOF-SW                  PIC X(01) VALUE 'N'.
           88  END-OF-FILE            VALUE 'Y'.
       01  WS-TARIFF-SW               PIC X(01) VALUE 'N'.
           88  END-OF-TARIFF          VALUE 'Y'.
       01  WS-BILLED-SW               PIC X(01).
           88  ALREADY-BILLED         VALUE 'Y'.
           88  NOT-BILLED             VALUE 'N'.
       01  WS-RC                      PIC S9(04) COMP VALUE 0.
       01  WS-LATE-FEE                PIC S9(07)V99 COMP-3 VALUE 50.
       01  WS-DAYS-TO-PAY             PIC S9(04) COMP VALUE 15.
       01  WS-DATE-NUM                PIC 9(08).
       01  WS-DATE-PARTS REDEFINES WS-DATE-NUM.
           05  WS-DATE-YYYY           PIC X(04).
           05  WS-DATE-MM             PIC X(02).
           05  WS-DATE-DD             PIC X(02).
       01  WS-DAY-NUMBER              PIC S9(09) COMP.
       01  WS-SQL-STEP                PIC X(20).
       01  WS-BILL-COUNT              PIC 9(05) VALUE 0.
       01  WS-SKIP-COUNT              PIC 9(05) VALUE 0.
       01  WS-REJ-COUNT               PIC 9(05) VALUE 0.
       PROCEDURE DIVISION.
       0000-MAIN.
           PERFORM 1000-INIT
           PERFORM 2000-PROCESS UNTIL END-OF-FILE
           PERFORM 9000-TERMINATE
           GOBACK.
       1000-INIT.
           OPEN INPUT CARD-FILE
           IF WS-CARD-FS NOT = '00'
               DISPLAY 'EB301E CANNOT OPEN DATECARD ' WS-CARD-FS
               PERFORM 9900-ABORT
           END-IF
           READ CARD-FILE
               AT END
                   DISPLAY 'EB302E DATECARD IS EMPTY'
                   PERFORM 9900-ABORT
           END-READ
           OPEN INPUT GOOD-FILE
           IF WS-GOOD-FS NOT = '00'
               DISPLAY 'EB303E CANNOT OPEN GOODIN ' WS-GOOD-FS
               PERFORM 9900-ABORT
           END-IF
           OPEN EXTEND REJ-FILE
           IF WS-REJ-FS NOT = '00'
               DISPLAY 'EB304E CANNOT OPEN REJOUT ' WS-REJ-FS
               PERFORM 9900-ABORT
           END-IF
           PERFORM 1100-SET-DATES
           PERFORM 1200-LOAD-TARIFF
           PERFORM 1300-READ.
      *    DUE DATE = BILL DATE + 15 DAYS
       1100-SET-DATES.
           MOVE CARD-BILL-DATE TO HV-BILL-DATE
           MOVE CARD-BILL-YYYY TO WS-DATE-YYYY
           MOVE CARD-BILL-MM TO WS-DATE-MM
           MOVE CARD-BILL-DD TO WS-DATE-DD
           COMPUTE WS-DAY-NUMBER =
               FUNCTION INTEGER-OF-DATE(WS-DATE-NUM) + WS-DAYS-TO-PAY
           COMPUTE WS-DATE-NUM =
               FUNCTION DATE-OF-INTEGER(WS-DAY-NUMBER)
           STRING WS-DATE-YYYY '-' WS-DATE-MM '-' WS-DATE-DD
               DELIMITED BY SIZE INTO HV-DUE-DATE.
       1200-LOAD-TARIFF.
           MOVE 0 TO TAR-COUNT
           MOVE 'OPEN TARIFF CURSOR' TO WS-SQL-STEP
           EXEC SQL OPEN TARCUR END-EXEC
           PERFORM 8000-CHECK-SQL
           PERFORM 1210-FETCH-TARIFF UNTIL END-OF-TARIFF
           EXEC SQL CLOSE TARCUR END-EXEC
           IF TAR-COUNT = 0
               DISPLAY 'EB305E TARIFF TABLE IS EMPTY'
               PERFORM 9900-ABORT
           END-IF.
       1210-FETCH-TARIFF.
           MOVE 'FETCH TARIFF' TO WS-SQL-STEP
           EXEC SQL
               FETCH TARCUR INTO :HV-TAR-TYPE, :HV-TAR-UPTO,
                                 :HV-TAR-RATE, :HV-TAR-FIXED
           END-EXEC
           IF SQLSTATE = '02000'
               SET END-OF-TARIFF TO TRUE
           ELSE
               PERFORM 8000-CHECK-SQL
               IF TAR-COUNT = 20
                   DISPLAY 'EB306E MORE THAN 20 TARIFF ROWS'
                   PERFORM 9900-ABORT
               END-IF
               ADD 1 TO TAR-COUNT
               SET TAR-IX TO TAR-COUNT
               MOVE HV-TAR-TYPE TO TAR-TYPE(TAR-IX)
               MOVE HV-TAR-UPTO TO TAR-UPTO(TAR-IX)
               MOVE HV-TAR-RATE TO TAR-RATE(TAR-IX)
               MOVE HV-TAR-FIXED TO TAR-FIXED(TAR-IX)
           END-IF.
       1300-READ.
           READ GOOD-FILE
               AT END SET END-OF-FILE TO TRUE
           END-READ.
       2000-PROCESS.
           MOVE GOOD-CUST-NO TO HV-CUST-NO
           MOVE GOOD-MONTH TO HV-MONTH
           PERFORM 2100-CHECK-BILLED
           IF ALREADY-BILLED
               ADD 1 TO WS-SKIP-COUNT
           ELSE
               PERFORM 2200-GET-PREVIOUS
               IF GOOD-READING < HV-PREV-READING
                   PERFORM 2300-REJECT-LOWER
               ELSE
                   PERFORM 2400-CALCULATE
                   PERFORM 2500-INSERT-BILL
               END-IF
           END-IF
           PERFORM 1300-READ.
       2100-CHECK-BILLED.
           MOVE 'CHECK ALREADY BILLED' TO WS-SQL-STEP
           EXEC SQL
               SELECT BILL_STATUS INTO :HV-OLD-STATUS
                 FROM BILL
                WHERE CUST_NO = :HV-CUST-NO
                  AND BILL_MONTH = :HV-MONTH
           END-EXEC
           IF SQLSTATE = '02000'
               SET NOT-BILLED TO TRUE
           ELSE
               PERFORM 8000-CHECK-SQL
               SET ALREADY-BILLED TO TRUE
           END-IF.
      *    LATEST EARLIER BILL, OR THE STARTING READING IF NONE
       2200-GET-PREVIOUS.
           MOVE 'GET PREVIOUS BILL' TO WS-SQL-STEP
           EXEC SQL
               SELECT CURR_READING, UNITS, BILL_STATUS, DUE_DATE
                 INTO :HV-PREV-READING, :HV-OLD-UNITS,
                      :HV-OLD-STATUS, :HV-OLD-DUE-DATE
                 FROM BILL
                WHERE CUST_NO = :HV-CUST-NO
                  AND BILL_MONTH < :HV-MONTH
                ORDER BY BILL_MONTH DESC
                FETCH FIRST 1 ROWS ONLY
           END-EXEC
           IF SQLSTATE = '02000'
               MOVE GOOD-START-READING TO HV-PREV-READING
               MOVE 0 TO HV-OLD-UNITS
               MOVE 'P' TO HV-OLD-STATUS
               MOVE SPACES TO HV-OLD-DUE-DATE
           ELSE
               PERFORM 8000-CHECK-SQL
           END-IF.
       2300-REJECT-LOWER.
           MOVE SPACES TO REJ-REC
           MOVE GOOD-CUST-NO TO REJ-CUST-NO
           MOVE GOOD-MONTH TO REJ-MONTH
           MOVE GOOD-READING TO REJ-VALUE
           MOVE 'LOWER THAN PREVIOUS READING' TO REJ-REASON
           WRITE REJ-REC
           IF WS-REJ-FS NOT = '00'
               DISPLAY 'EB307E REJOUT WRITE ERROR ' WS-REJ-FS
               PERFORM 9900-ABORT
           END-IF
           ADD 1 TO WS-REJ-COUNT.
       2400-CALCULATE.
           MOVE GOOD-READING TO HV-CURR-READING
           COMPUTE HV-UNITS = HV-CURR-READING - HV-PREV-READING
           MOVE GOOD-TYPE TO CALC-TYPE
           MOVE HV-UNITS TO CALC-UNITS
           CALL 'EBCALC' USING CALC-PARM TARIFF-TABLE
           IF CALC-NO-TARIFF
               DISPLAY 'EB308E NO TARIFF FOR TYPE ' CALC-TYPE
               PERFORM 9900-ABORT
           END-IF
           MOVE CALC-ENERGY TO HV-ENERGY
           MOVE CALC-FIXED TO HV-FIXED
      *    DATES ARE YYYY-MM-DD, SO THEY COMPARE CORRECTLY AS TEXT
           IF HV-OLD-STATUS = 'U'
               AND HV-OLD-DUE-DATE < HV-BILL-DATE
               MOVE WS-LATE-FEE TO HV-LATE-FEE
           ELSE
               MOVE 0 TO HV-LATE-FEE
           END-IF
           IF HV-OLD-UNITS > 0 AND HV-UNITS > HV-OLD-UNITS * 2
               MOVE 'H' TO HV-HIGH-FLAG
           ELSE
               MOVE ' ' TO HV-HIGH-FLAG
           END-IF
           COMPUTE HV-AMOUNT = HV-ENERGY + HV-FIXED + HV-LATE-FEE.
       2500-INSERT-BILL.
           MOVE 'INSERT BILL' TO WS-SQL-STEP
           EXEC SQL
               INSERT INTO BILL
                 (CUST_NO, BILL_MONTH, PREV_READING, CURR_READING,
                  UNITS, ENERGY_CHARGE, FIXED_CHARGE, LATE_FEE,
                  AMOUNT, BILL_DATE, DUE_DATE, BILL_STATUS,
                  HIGH_FLAG)
               VALUES
                 (:HV-CUST-NO, :HV-MONTH, :HV-PREV-READING,
                  :HV-CURR-READING, :HV-UNITS, :HV-ENERGY,
                  :HV-FIXED, :HV-LATE-FEE, :HV-AMOUNT,
                  CAST(:HV-BILL-DATE AS DATE),
                  CAST(:HV-DUE-DATE AS DATE),
                  'U', :HV-HIGH-FLAG)
           END-EXEC
           PERFORM 8000-CHECK-SQL
           ADD 1 TO WS-BILL-COUNT.
       8000-CHECK-SQL.
           IF SQLSTATE NOT = '00000'
               DISPLAY 'EB309E SQL ERROR IN ' WS-SQL-STEP
               DISPLAY 'EB309E SQLSTATE ' SQLSTATE
                   ' CUSTOMER ' HV-CUST-NO
               DISPLAY SQLERRMC
               PERFORM 9900-ABORT
           END-IF.
       9000-TERMINATE.
           MOVE 'COMMIT' TO WS-SQL-STEP
           EXEC SQL COMMIT END-EXEC
           PERFORM 8000-CHECK-SQL
           CLOSE CARD-FILE GOOD-FILE REJ-FILE
           DISPLAY 'EB300I BILLS CREATED     ' WS-BILL-COUNT
           DISPLAY 'EB300I ALREADY BILLED    ' WS-SKIP-COUNT
           DISPLAY 'EB300I READINGS REJECTED ' WS-REJ-COUNT
           IF WS-REJ-COUNT > 0
               MOVE 4 TO WS-RC
           END-IF
           MOVE WS-RC TO RETURN-CODE.
       9900-ABORT.
           EXEC SQL ROLLBACK END-EXEC
           DISPLAY 'EB399E EBBILL STOPPED, NO BILLS WERE SAVED'
           MOVE 12 TO RETURN-CODE
           GOBACK.
