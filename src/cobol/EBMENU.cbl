      *****************************************************************
      * PROGRAM : EBMENU      TRANSACTION : EBMN      MAP : EBM01
      * PURPOSE : MENU. 1 GOES TO CUSTOMERS, 2 GOES TO PAYMENTS
      * KEYS    : ENTER = GO, PF3 = END THE SESSION
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EBMENU.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY EBS01.
       COPY DFHAID.
       01  WS-RESP                    PIC S9(08) COMP.
       01  WS-COMM                    PIC X(20) VALUE SPACES.
       01  WS-BYE                     PIC X(20) VALUE 'SESSION ENDED'.
       LINKAGE SECTION.
       01  DFHCOMMAREA                PIC X(20).
       PROCEDURE DIVISION.
       0000-MAIN.
      *    NO COMMAREA MEANS THE FIRST TIME IN: JUST SHOW THE MENU
           IF EIBCALEN = 0
               MOVE LOW-VALUES TO EBM01O
               PERFORM 1000-SEND
           END-IF
           IF EIBAID = DFHPF3
               EXEC CICS SEND TEXT FROM(WS-BYE) ERASE END-EXEC
               EXEC CICS RETURN END-EXEC
           END-IF
           EXEC CICS RECEIVE MAP('EBM01') MAPSET('EBS01')
               INTO(EBM01I) RESP(WS-RESP) END-EXEC
           EVALUATE OPTI
               WHEN '1'
                   EXEC CICS XCTL PROGRAM('EBCUST') END-EXEC
               WHEN '2'
                   EXEC CICS XCTL PROGRAM('EBPAY') END-EXEC
               WHEN OTHER
                   MOVE LOW-VALUES TO EBM01O
                   MOVE 'EB001E ENTER 1 OR 2' TO MSGO
           END-EVALUATE
           PERFORM 1000-SEND.
       1000-SEND.
           EXEC CICS SEND MAP('EBM01') MAPSET('EBS01')
               FROM(EBM01O) ERASE END-EXEC
           EXEC CICS RETURN TRANSID('EBMN')
               COMMAREA(WS-COMM) LENGTH(20) END-EXEC.
