      *****************************************************************
      * PROGRAM : EBRPT
      * PURPOSE : PRINT THE BILLS, THE REJECTS AND THE TOTALS
      * INPUT   : DATECARD  BILLING MONTH AND BILL DATE
      *           REJIN     REJECTS FROM EBVALID AND EBBILL
      *           DB2       BILL
      * OUTPUT  : REPORT    132 BYTE PRINT LINES
      * RETURNS : 0 PRINTED, 12 FILE OR SQL ERROR
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EBRPT.
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT CARD-FILE ASSIGN TO DATECARD
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS WS-CARD-FS.
           SELECT REJ-FILE ASSIGN TO REJIN
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS WS-REJ-FS.
           SELECT PRINT-FILE ASSIGN TO REPORT1
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS WS-PRINT-FS.
       DATA DIVISION.
       FILE SECTION.
       FD  CARD-FILE
           RECORDING MODE IS F.
       COPY EBCARDR.
       FD  REJ-FILE
           RECORDING MODE IS F.
       COPY EBREJR.
       FD  PRINT-FILE
           RECORDING MODE IS F.
       01  PRINT-REC                  PIC X(132).
       WORKING-STORAGE SECTION.
           EXEC SQL INCLUDE SQLCA END-EXEC.
      *    HOST VARIABLES
       01  HV-MONTH                   PIC X(07).
       01  HV-CUST-NO                 PIC X(06).
       01  HV-PREV-READING            PIC S9(09) COMP.
       01  HV-CURR-READING            PIC S9(09) COMP.
       01  HV-UNITS                   PIC S9(09) COMP.
       01  HV-ENERGY                  PIC S9(09)V99 COMP-3.
       01  HV-FIXED                   PIC S9(07)V99 COMP-3.
       01  HV-LATE-FEE                PIC S9(07)V99 COMP-3.
       01  HV-AMOUNT                  PIC S9(09)V99 COMP-3.
       01  HV-DUE-DATE                PIC X(10).
       01  HV-HIGH-FLAG               PIC X(01).
       01  HV-UNPAID                  PIC S9(09)V99 COMP-3.
           EXEC SQL
               DECLARE BILLCUR CURSOR FOR
               SELECT CUST_NO, PREV_READING, CURR_READING, UNITS,
                      ENERGY_CHARGE, FIXED_CHARGE, LATE_FEE,
                      AMOUNT, DUE_DATE, HIGH_FLAG
                 FROM BILL
                WHERE BILL_MONTH = :HV-MONTH
                ORDER BY CUST_NO
           END-EXEC.
      *    WORK FIELDS
       01  WS-CARD-FS                 PIC X(02).
       01  WS-REJ-FS                  PIC X(02).
       01  WS-PRINT-FS                PIC X(02).
       01  WS-BILL-SW                 PIC X(01) VALUE 'N'.
           88  END-OF-BILLS           VALUE 'Y'.
       01  WS-REJ-SW                  PIC X(01) VALUE 'N'.
           88  END-OF-REJECTS         VALUE 'Y'.
       01  WS-BILL-COUNT              PIC S9(05) COMP-3 VALUE 0.
       01  WS-REJ-COUNT               PIC S9(05) COMP-3 VALUE 0.
       01  WS-UNIT-TOTAL              PIC S9(09) COMP-3 VALUE 0.
       01  WS-AMOUNT-TOTAL            PIC S9(09)V99 COMP-3 VALUE 0.
      *    PRINT LINES
       01  TITLE-LINE.
           05  FILLER                 PIC X(26)
               VALUE 'ELECTRICITY BILL REPORT'.
           05  FILLER                 PIC X(07) VALUE 'MONTH: '.
           05  TL-MONTH               PIC X(07).
           05  FILLER                 PIC X(04) VALUE SPACES.
           05  FILLER                 PIC X(11) VALUE 'BILL DATE: '.
           05  TL-BILL-DATE           PIC X(10).
           05  FILLER                 PIC X(67) VALUE SPACES.
       01  BILL-HEADING.
           05  FILLER                 PIC X(44)
               VALUE 'CUSTOMER  PREVIOUS   CURRENT     UNITS      '.
           05  FILLER                 PIC X(44)
               VALUE '    ENERGY      FIXED   LATE FEE        AMOU'.
           05  FILLER                 PIC X(44)
               VALUE 'NT  DUE DATE   HIGH                         '.
       01  BILL-LINE.
           05  BL-CUST-NO             PIC X(06).
           05  FILLER                 PIC X(03) VALUE SPACES.
           05  BL-PREV                PIC Z,ZZZ,ZZ9.
           05  FILLER                 PIC X(01) VALUE SPACES.
           05  BL-CURR                PIC Z,ZZZ,ZZ9.
           05  FILLER                 PIC X(01) VALUE SPACES.
           05  BL-UNITS               PIC Z,ZZZ,ZZ9.
           05  FILLER                 PIC X(02) VALUE SPACES.
           05  BL-ENERGY              PIC ZZZ,ZZZ,ZZ9.99.
           05  FILLER                 PIC X(01) VALUE SPACES.
           05  BL-FIXED               PIC ZZZ,ZZ9.99.
           05  FILLER                 PIC X(01) VALUE SPACES.
           05  BL-LATE                PIC ZZZ,ZZ9.99.
           05  BL-AMOUNT              PIC ZZZ,ZZZ,ZZ9.99.
           05  FILLER                 PIC X(02) VALUE SPACES.
           05  BL-DUE-DATE            PIC X(10).
           05  FILLER                 PIC X(02) VALUE SPACES.
           05  BL-HIGH                PIC X(01).
           05  FILLER                 PIC X(27) VALUE SPACES.
       01  REJECT-HEADING.
           05  FILLER                 PIC X(132)
               VALUE 'REJECTED  MONTH    READING  REASON'.
       01  REJECT-LINE.
           05  RL-CUST-NO             PIC X(06).
           05  FILLER                 PIC X(04) VALUE SPACES.
           05  RL-MONTH               PIC X(07).
           05  FILLER                 PIC X(02) VALUE SPACES.
           05  RL-VALUE               PIC X(07).
           05  FILLER                 PIC X(02) VALUE SPACES.
           05  RL-REASON              PIC X(30).
           05  FILLER                 PIC X(74) VALUE SPACES.
       01  COUNT-LINE.
           05  CL-TEXT                PIC X(30).
           05  CL-COUNT               PIC ZZZ,ZZZ,ZZ9.
           05  FILLER                 PIC X(91) VALUE SPACES.
       01  MONEY-LINE.
           05  ML-TEXT                PIC X(30).
           05  ML-AMOUNT              PIC ZZZ,ZZZ,ZZ9.99.
           05  FILLER                 PIC X(88) VALUE SPACES.
       PROCEDURE DIVISION.
       0000-MAIN.
           PERFORM 1000-INIT
           PERFORM 2000-PRINT-BILLS
           PERFORM 3000-PRINT-REJECTS
           PERFORM 4000-PRINT-TOTALS
           PERFORM 9000-TERMINATE
           GOBACK.
       1000-INIT.
           OPEN INPUT CARD-FILE
           IF WS-CARD-FS NOT = '00'
               DISPLAY 'EB401E CANNOT OPEN DATECARD ' WS-CARD-FS
               PERFORM 9900-ABORT
           END-IF
           READ CARD-FILE
               AT END
                   DISPLAY 'EB402E DATECARD IS EMPTY'
                   PERFORM 9900-ABORT
           END-READ
           OPEN INPUT REJ-FILE
           IF WS-REJ-FS NOT = '00'
               DISPLAY 'EB403E CANNOT OPEN REJIN ' WS-REJ-FS
               PERFORM 9900-ABORT
           END-IF
           OPEN OUTPUT PRINT-FILE
           IF WS-PRINT-FS NOT = '00'
               DISPLAY 'EB404E CANNOT OPEN REPORT1 ' WS-PRINT-FS
               PERFORM 9900-ABORT
           END-IF
           MOVE CARD-MONTH TO HV-MONTH
           MOVE CARD-MONTH TO TL-MONTH
           MOVE CARD-BILL-DATE TO TL-BILL-DATE
           WRITE PRINT-REC FROM TITLE-LINE
           PERFORM 8100-BLANK-LINE.
       2000-PRINT-BILLS.
           WRITE PRINT-REC FROM BILL-HEADING
           EXEC SQL OPEN BILLCUR END-EXEC
           PERFORM 8000-CHECK-SQL
           PERFORM 2100-FETCH-BILL
           PERFORM 2200-ONE-BILL UNTIL END-OF-BILLS
           EXEC SQL CLOSE BILLCUR END-EXEC
           PERFORM 8100-BLANK-LINE.
       2100-FETCH-BILL.
           EXEC SQL
               FETCH BILLCUR
                INTO :HV-CUST-NO, :HV-PREV-READING,
                     :HV-CURR-READING, :HV-UNITS, :HV-ENERGY,
                     :HV-FIXED, :HV-LATE-FEE, :HV-AMOUNT,
                     :HV-DUE-DATE, :HV-HIGH-FLAG
           END-EXEC
           IF SQLSTATE = '02000'
               SET END-OF-BILLS TO TRUE
           ELSE
               PERFORM 8000-CHECK-SQL
           END-IF.
       2200-ONE-BILL.
           MOVE HV-CUST-NO TO BL-CUST-NO
           MOVE HV-PREV-READING TO BL-PREV
           MOVE HV-CURR-READING TO BL-CURR
           MOVE HV-UNITS TO BL-UNITS
           MOVE HV-ENERGY TO BL-ENERGY
           MOVE HV-FIXED TO BL-FIXED
           MOVE HV-LATE-FEE TO BL-LATE
           MOVE HV-AMOUNT TO BL-AMOUNT
           MOVE HV-DUE-DATE TO BL-DUE-DATE
           MOVE HV-HIGH-FLAG TO BL-HIGH
           WRITE PRINT-REC FROM BILL-LINE
           ADD 1 TO WS-BILL-COUNT
           ADD HV-UNITS TO WS-UNIT-TOTAL
           ADD HV-AMOUNT TO WS-AMOUNT-TOTAL
           PERFORM 2100-FETCH-BILL.
       3000-PRINT-REJECTS.
           WRITE PRINT-REC FROM REJECT-HEADING
           PERFORM 3100-READ-REJECT
           PERFORM 3200-ONE-REJECT UNTIL END-OF-REJECTS
           PERFORM 8100-BLANK-LINE.
       3100-READ-REJECT.
           READ REJ-FILE
               AT END SET END-OF-REJECTS TO TRUE
           END-READ.
       3200-ONE-REJECT.
           MOVE REJ-CUST-NO TO RL-CUST-NO
           MOVE REJ-MONTH TO RL-MONTH
           MOVE REJ-VALUE TO RL-VALUE
           MOVE REJ-REASON TO RL-REASON
           WRITE PRINT-REC FROM REJECT-LINE
           ADD 1 TO WS-REJ-COUNT
           PERFORM 3100-READ-REJECT.
       4000-PRINT-TOTALS.
           MOVE 'TOTAL BILLS' TO CL-TEXT
           MOVE WS-BILL-COUNT TO CL-COUNT
           WRITE PRINT-REC FROM COUNT-LINE
           MOVE 'TOTAL UNITS' TO CL-TEXT
           MOVE WS-UNIT-TOTAL TO CL-COUNT
           WRITE PRINT-REC FROM COUNT-LINE
           MOVE 'TOTAL REJECTS' TO CL-TEXT
           MOVE WS-REJ-COUNT TO CL-COUNT
           WRITE PRINT-REC FROM COUNT-LINE
           MOVE 'TOTAL AMOUNT' TO ML-TEXT
           MOVE WS-AMOUNT-TOTAL TO ML-AMOUNT
           WRITE PRINT-REC FROM MONEY-LINE
           EXEC SQL
               SELECT COALESCE(SUM(AMOUNT), 0) INTO :HV-UNPAID
                 FROM BILL
                WHERE BILL_STATUS = 'U'
           END-EXEC
           PERFORM 8000-CHECK-SQL
           MOVE 'UNPAID, ALL MONTHS' TO ML-TEXT
           MOVE HV-UNPAID TO ML-AMOUNT
           WRITE PRINT-REC FROM MONEY-LINE.
       8000-CHECK-SQL.
           IF SQLSTATE NOT = '00000'
               DISPLAY 'EB405E SQL ERROR, SQLSTATE ' SQLSTATE
               DISPLAY SQLERRMC
               PERFORM 9900-ABORT
           END-IF.
       8100-BLANK-LINE.
           MOVE SPACES TO PRINT-REC
           WRITE PRINT-REC.
       9000-TERMINATE.
           CLOSE CARD-FILE REJ-FILE PRINT-FILE
           DISPLAY 'EB400I REPORT PRINTED FOR ' HV-MONTH
           MOVE 0 TO RETURN-CODE.
       9900-ABORT.
           DISPLAY 'EB499E EBRPT STOPPED'
           MOVE 12 TO RETURN-CODE
           GOBACK.
