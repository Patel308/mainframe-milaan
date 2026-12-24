      *****************************************************************
      * PROGRAM : EBCUST      TRANSACTION : EBCU      MAP : EBM02
      * PURPOSE : VIEW OR ADD A CUSTOMER IN THE KSDS CUSTMAST
      * KEYS    : ENTER = VIEW, PF5 = ADD, PF3 = MENU
      * NOTE    : THE PROGRAM ENDS AFTER EVERY SCREEN
      *           (PSEUDO-CONVERSATIONAL)
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EBCUST.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY EBS02.
       COPY DFHAID.
       COPY EBCUSTR.
       01  WS-RESP                    PIC S9(08) COMP.
       01  WS-COMM                    PIC X(20) VALUE 'CUST'.
       LINKAGE SECTION.
       01  DFHCOMMAREA                PIC X(20).
       PROCEDURE DIVISION.
       0000-MAIN.
           IF EIBCALEN = 0
               MOVE LOW-VALUES TO EBM02O
               MOVE 'EB002I TYPE A NUMBER TO VIEW, OR ALL FIELDS TO ADD'
                   TO MSGO
               PERFORM 9000-SEND
           END-IF
           IF EIBAID = DFHPF3
               EXEC CICS XCTL PROGRAM('EBMENU') END-EXEC
           END-IF
           EXEC CICS RECEIVE MAP('EBM02') MAPSET('EBS02')
               INTO(EBM02I) RESP(WS-RESP) END-EXEC
           IF WS-RESP = DFHRESP(MAPFAIL)
               MOVE LOW-VALUES TO EBM02O
               MOVE 'EB006E NOTHING ENTERED' TO MSGO
               PERFORM 9000-SEND
           END-IF
           MOVE LOW-VALUES TO MSGO
           EVALUATE TRUE
               WHEN CUSTNOL = 0 OR CUSTNOI IS NOT NUMERIC
                   MOVE 'EB007E CUSTOMER NUMBER MUST BE 6 DIGITS'
                       TO MSGO
               WHEN EIBAID = DFHENTER
                   PERFORM 1000-VIEW
               WHEN EIBAID = DFHPF5
                   PERFORM 2000-ADD
               WHEN OTHER
                   MOVE 'EB008E KEY NOT USED HERE' TO MSGO
           END-EVALUATE
           PERFORM 9000-SEND.
       1000-VIEW.
           MOVE CUSTNOI TO CUST-NO
           EXEC CICS READ FILE('CUSTMAST') INTO(CUST-REC)
               RIDFLD(CUST-NO) RESP(WS-RESP) END-EXEC
           EVALUATE WS-RESP
               WHEN DFHRESP(NORMAL)
                   PERFORM 1100-SHOW-CUSTOMER
                   MOVE 'EB003I CUSTOMER FOUND' TO MSGO
               WHEN DFHRESP(NOTFND)
                   MOVE SPACES TO CNAMEO CTYPEO CSTARTO CSTATO
                   MOVE 'EB004E CUSTOMER NOT FOUND' TO MSGO
               WHEN OTHER
                   MOVE 'EB005E FILE ERROR' TO MSGO
           END-EVALUATE.
       1100-SHOW-CUSTOMER.
           MOVE CUST-NO TO CUSTNOO
           MOVE CUST-NAME TO CNAMEO
           MOVE CUST-TYPE TO CTYPEO
           MOVE CUST-START-READING TO CSTARTO
           IF CUST-STATUS = 'A'
               MOVE 'ACTIVE' TO CSTATO
           ELSE
               MOVE 'INACTIVE' TO CSTATO
           END-IF.
       2000-ADD.
           EVALUATE TRUE
               WHEN CNAMEL = 0 OR CNAMEI = SPACES
                   MOVE 'EB020E NAME IS MISSING' TO MSGO
               WHEN CTYPEI NOT = 'D' AND CTYPEI NOT = 'C'
                   MOVE 'EB021E TYPE MUST BE D OR C' TO MSGO
               WHEN CSTARTL = 0 OR CSTARTI IS NOT NUMERIC
                   MOVE 'EB022E START READING MUST BE A NUMBER' TO MSGO
               WHEN OTHER
                   PERFORM 2100-WRITE-CUSTOMER
           END-EVALUATE.
       2100-WRITE-CUSTOMER.
           MOVE SPACES TO CUST-REC
           MOVE CUSTNOI TO CUST-NO
           MOVE CNAMEI TO CUST-NAME
           MOVE CTYPEI TO CUST-TYPE
           MOVE 'A' TO CUST-STATUS
           MOVE CSTARTI TO CUST-START-READING
           EXEC CICS WRITE FILE('CUSTMAST') FROM(CUST-REC)
               RIDFLD(CUST-NO) RESP(WS-RESP) END-EXEC
           EVALUATE WS-RESP
               WHEN DFHRESP(NORMAL)
                   PERFORM 1100-SHOW-CUSTOMER
                   MOVE 'EB023I CUSTOMER ADDED' TO MSGO
               WHEN DFHRESP(DUPREC)
                   MOVE 'EB024E CUSTOMER NUMBER ALREADY EXISTS' TO MSGO
               WHEN OTHER
                   MOVE 'EB005E FILE ERROR' TO MSGO
           END-EVALUATE.
       9000-SEND.
           EXEC CICS SEND MAP('EBM02') MAPSET('EBS02')
               FROM(EBM02O) ERASE END-EXEC
           EXEC CICS RETURN TRANSID('EBCU')
               COMMAREA(WS-COMM) LENGTH(20) END-EXEC.
