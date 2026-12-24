      *****************************************************************
      * PROGRAM : EBLOAD
      * PURPOSE : LOAD THE STARTING CUSTOMERS INTO THE VSAM KSDS
      * INPUT   : CUSTIN    CUSTOMER FILE, SORTED BY CUSTOMER NUMBER
      * OUTPUT  : CUSTMAST  CUSTOMER MASTER (KSDS, EMPTY AT THE START)
      * RETURNS : 0 ALL LOADED, 4 SOME SKIPPED, 12 FILE ERROR
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EBLOAD.
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT CUSTIN-FILE ASSIGN TO CUSTIN
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS WS-CUSTIN-FS.
           SELECT CUST-FILE ASSIGN TO CUSTMAST
               ORGANIZATION IS INDEXED
               ACCESS MODE IS SEQUENTIAL
               RECORD KEY IS CUST-NO
               FILE STATUS IS WS-CUST-FS.
       DATA DIVISION.
       FILE SECTION.
       FD  CUSTIN-FILE
           RECORDING MODE IS F.
       01  CUSTIN-REC                 PIC X(80).
       FD  CUST-FILE.
       COPY EBCUSTR.
       WORKING-STORAGE SECTION.
       01  WS-CUSTIN-FS               PIC X(02).
       01  WS-CUST-FS                 PIC X(02).
       01  WS-EOF-SW                  PIC X(01) VALUE 'N'.
           88  END-OF-FILE            VALUE 'Y'.
       01  WS-RC                      PIC S9(04) COMP VALUE 0.
       01  WS-LOADED                  PIC 9(05) VALUE 0.
       01  WS-SKIPPED                 PIC 9(05) VALUE 0.
       PROCEDURE DIVISION.
       0000-MAIN.
           PERFORM 1000-INIT
           PERFORM 2000-PROCESS UNTIL END-OF-FILE
           PERFORM 9000-TERMINATE
           GOBACK.
       1000-INIT.
           OPEN INPUT CUSTIN-FILE
           IF WS-CUSTIN-FS NOT = '00'
               DISPLAY 'EB101E CANNOT OPEN CUSTIN, STATUS '
                   WS-CUSTIN-FS
               MOVE 12 TO RETURN-CODE
               GOBACK
           END-IF
           OPEN OUTPUT CUST-FILE
           IF WS-CUST-FS NOT = '00'
               DISPLAY 'EB102E CANNOT OPEN CUSTMAST, STATUS '
                   WS-CUST-FS
               MOVE 12 TO RETURN-CODE
               GOBACK
           END-IF
           PERFORM 1100-READ.
       1100-READ.
           READ CUSTIN-FILE
               AT END SET END-OF-FILE TO TRUE
           END-READ.
       2000-PROCESS.
           MOVE CUSTIN-REC TO CUST-REC
           IF CUST-NO IS NUMERIC
               AND (CUST-TYPE = 'D' OR 'C')
               AND (CUST-STATUS = 'A' OR 'I')
               AND CUST-START-READING IS NUMERIC
               PERFORM 2100-WRITE
           ELSE
               DISPLAY 'EB103W BAD CUSTOMER RECORD ' CUST-NO
               ADD 1 TO WS-SKIPPED
           END-IF
           PERFORM 1100-READ.
       2100-WRITE.
           WRITE CUST-REC
           EVALUATE WS-CUST-FS
               WHEN '00'
                   ADD 1 TO WS-LOADED
               WHEN '21'
               WHEN '22'
                   DISPLAY 'EB104W DUPLICATE OR OUT OF ORDER ' CUST-NO
                   ADD 1 TO WS-SKIPPED
               WHEN OTHER
                   DISPLAY 'EB105E WRITE FAILED, STATUS ' WS-CUST-FS
                   MOVE 12 TO WS-RC
                   SET END-OF-FILE TO TRUE
           END-EVALUATE.
       9000-TERMINATE.
           CLOSE CUSTIN-FILE CUST-FILE
           DISPLAY 'EB100I CUSTOMERS LOADED  ' WS-LOADED
           DISPLAY 'EB100I CUSTOMERS SKIPPED ' WS-SKIPPED
           IF WS-RC = 0 AND WS-SKIPPED > 0
               MOVE 4 TO WS-RC
           END-IF
           MOVE WS-RC TO RETURN-CODE.
