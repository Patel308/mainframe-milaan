      *****************************************************************
      * PROGRAM : EBPAY       TRANSACTION : EBPY      MAP : EBM03
      * PURPOSE : SHOW THE OLDEST UNPAID BILL, THEN PAY IT
      * KEYS    : ENTER = SHOW, PF5 = PAY, PF12 = CANCEL, PF3 = MENU
      * TABLES  : BILL (READ, UPDATE), PAYMENT (INSERT)
      * NOTE    : THE COMMAREA REMEMBERS WHICH BILL WAS SHOWN, SO PF5
      *           PAYS EXACTLY THE BILL THE USER SAW
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EBPAY.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
           EXEC SQL INCLUDE SQLCA END-EXEC.
       COPY EBS03.
       COPY DFHAID.
       01  HV-CUST-NO                 PIC X(06).
       01  HV-MONTH                   PIC X(07).
       01  HV-UNITS                   PIC S9(09) COMP.
       01  HV-AMOUNT                  PIC S9(09)V99 COMP-3.
       01  HV-DUE-DATE                PIC X(10).
       01  HV-STATUS                  PIC X(01).
       01  HV-PAID-DATE               PIC X(10).
       01  WS-RESP                    PIC S9(08) COMP.
       01  WS-ABSTIME                 PIC S9(15) COMP-3.
       01  WS-UNITS-EDIT              PIC Z,ZZZ,ZZ9.
       01  WS-AMOUNT-EDIT             PIC ZZZ,ZZZ,ZZ9.99.
       01  WS-COMM.
           05  WS-STATE               PIC X(01) VALUE 'N'.
               88  BILL-IS-SHOWN      VALUE 'S'.
               88  NO-BILL-SHOWN      VALUE 'N'.
           05  WS-SHOWN-CUST          PIC X(06) VALUE SPACES.
           05  WS-SHOWN-MONTH         PIC X(07) VALUE SPACES.
           05  FILLER                 PIC X(06) VALUE SPACES.
       LINKAGE SECTION.
       01  DFHCOMMAREA                PIC X(20).
       PROCEDURE DIVISION.
       0000-MAIN.
           IF EIBCALEN = 0
               MOVE LOW-VALUES TO EBM03O
               MOVE 'EB010I TYPE A CUSTOMER NUMBER' TO MSGO
               PERFORM 9000-SEND
           END-IF
           MOVE DFHCOMMAREA TO WS-COMM
           EVALUATE EIBAID
               WHEN DFHPF3
                   EXEC CICS XCTL PROGRAM('EBMENU') END-EXEC
               WHEN DFHENTER
                   PERFORM 1000-SHOW-BILL
               WHEN DFHPF5
                   PERFORM 2000-PAY-BILL
               WHEN DFHPF12
                   MOVE LOW-VALUES TO EBM03O
                   SET NO-BILL-SHOWN TO TRUE
                   MOVE 'EB014I CANCELLED, NOTHING WAS PAID' TO MSGO
               WHEN OTHER
                   MOVE LOW-VALUES TO EBM03O
                   SET NO-BILL-SHOWN TO TRUE
                   MOVE 'EB008E KEY NOT USED HERE' TO MSGO
           END-EVALUATE
           PERFORM 9000-SEND.
       1000-SHOW-BILL.
           SET NO-BILL-SHOWN TO TRUE
           EXEC CICS RECEIVE MAP('EBM03') MAPSET('EBS03')
               INTO(EBM03I) RESP(WS-RESP) END-EXEC
           IF WS-RESP = DFHRESP(MAPFAIL) OR CUSTNOI IS NOT NUMERIC
               MOVE LOW-VALUES TO EBM03O
               MOVE 'EB015E CUSTOMER NUMBER MUST BE 6 DIGITS' TO MSGO
           ELSE
               MOVE CUSTNOI TO HV-CUST-NO
               MOVE LOW-VALUES TO EBM03O
               MOVE HV-CUST-NO TO CUSTNOO
               PERFORM 1100-FIND-OLDEST
           END-IF.
       1100-FIND-OLDEST.
           EXEC SQL
               SELECT BILL_MONTH, UNITS, AMOUNT, DUE_DATE
                 INTO :HV-MONTH, :HV-UNITS, :HV-AMOUNT, :HV-DUE-DATE
                 FROM BILL
                WHERE CUST_NO = :HV-CUST-NO
                  AND BILL_STATUS = 'U'
                ORDER BY BILL_MONTH
                FETCH FIRST 1 ROWS ONLY
           END-EXEC
           EVALUATE SQLSTATE
               WHEN '00000'
                   MOVE HV-MONTH TO BMONTHO
                   MOVE HV-UNITS TO WS-UNITS-EDIT
                   MOVE WS-UNITS-EDIT TO BUNITSO
                   MOVE HV-AMOUNT TO WS-AMOUNT-EDIT
                   MOVE WS-AMOUNT-EDIT TO AMTOUTO
                   MOVE HV-DUE-DATE TO DUEDTO
                   SET BILL-IS-SHOWN TO TRUE
                   MOVE HV-CUST-NO TO WS-SHOWN-CUST
                   MOVE HV-MONTH TO WS-SHOWN-MONTH
                   MOVE 'EB016I PRESS PF5 TO PAY OR PF12 TO CANCEL'
                       TO MSGO
               WHEN '02000'
                   MOVE 'EB012I NO UNPAID BILL' TO MSGO
               WHEN OTHER
                   MOVE 'EB013E DATABASE ERROR' TO MSGO
           END-EVALUATE.
       2000-PAY-BILL.
           EXEC CICS RECEIVE MAP('EBM03') MAPSET('EBS03')
               INTO(EBM03I) RESP(WS-RESP) END-EXEC
           EVALUATE TRUE
               WHEN NO-BILL-SHOWN
                   MOVE LOW-VALUES TO EBM03O
                   MOVE 'EB017E SHOW A BILL FIRST WITH ENTER' TO MSGO
               WHEN WS-RESP = DFHRESP(NORMAL)
                    AND CUSTNOL > 0
                    AND CUSTNOI NOT = WS-SHOWN-CUST
                   MOVE LOW-VALUES TO EBM03O
                   SET NO-BILL-SHOWN TO TRUE
                   MOVE 'EB018E CUSTOMER CHANGED, PRESS ENTER FIRST'
                       TO MSGO
               WHEN OTHER
                   MOVE LOW-VALUES TO EBM03O
                   MOVE WS-SHOWN-CUST TO HV-CUST-NO CUSTNOO
                   MOVE WS-SHOWN-MONTH TO HV-MONTH BMONTHO
                   SET NO-BILL-SHOWN TO TRUE
                   PERFORM 2100-CHECK-STILL-UNPAID
           END-EVALUATE.
      *    ANOTHER USER MAY HAVE PAID WHILE THE BILL WAS ON THE SCREEN
       2100-CHECK-STILL-UNPAID.
           EXEC SQL
               SELECT AMOUNT, BILL_STATUS
                 INTO :HV-AMOUNT, :HV-STATUS
                 FROM BILL
                WHERE CUST_NO = :HV-CUST-NO
                  AND BILL_MONTH = :HV-MONTH
           END-EXEC
           EVALUATE TRUE
               WHEN SQLSTATE NOT = '00000'
                   MOVE 'EB013E DATABASE ERROR' TO MSGO
               WHEN HV-STATUS NOT = 'U'
                   MOVE 'EB019E BILL WAS ALREADY PAID' TO MSGO
               WHEN OTHER
                   PERFORM 2200-RECORD-PAYMENT
           END-EVALUATE.
      *    BOTH CHANGES ARE SAVED TOGETHER, OR NEITHER IS
       2200-RECORD-PAYMENT.
           EXEC CICS ASKTIME ABSTIME(WS-ABSTIME) END-EXEC
           EXEC CICS FORMATTIME ABSTIME(WS-ABSTIME)
               YYYYMMDD(HV-PAID-DATE) DATESEP('-') END-EXEC
           EXEC SQL
               INSERT INTO PAYMENT
                 (CUST_NO, BILL_MONTH, PAID_DATE, AMOUNT)
               VALUES
                 (:HV-CUST-NO, :HV-MONTH,
                  CAST(:HV-PAID-DATE AS DATE), :HV-AMOUNT)
           END-EXEC
           IF SQLSTATE = '00000'
               EXEC SQL
                   UPDATE BILL
                      SET BILL_STATUS = 'P'
                    WHERE CUST_NO = :HV-CUST-NO
                      AND BILL_MONTH = :HV-MONTH
               END-EXEC
           END-IF
           IF SQLSTATE = '00000'
               EXEC CICS SYNCPOINT END-EXEC
               MOVE HV-AMOUNT TO WS-AMOUNT-EDIT
               MOVE WS-AMOUNT-EDIT TO AMTOUTO
               MOVE 'EB011I PAYMENT RECORDED' TO MSGO
           ELSE
               EXEC CICS SYNCPOINT ROLLBACK END-EXEC
               MOVE 'EB013E DATABASE ERROR, NOTHING WAS PAID' TO MSGO
           END-IF.
       9000-SEND.
           EXEC CICS SEND MAP('EBM03') MAPSET('EBS03')
               FROM(EBM03O) ERASE END-EXEC
           EXEC CICS RETURN TRANSID('EBPY')
               COMMAREA(WS-COMM) LENGTH(20) END-EXEC.
