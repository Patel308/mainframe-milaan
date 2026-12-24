      *****************************************************************
      * PC ONLY. STANDS IN FOR IKJEFT01 WITH RUN PROGRAM(...):
      * CONNECTS TO THE DATABASE, CALLS THE PROGRAM, KEEPS ITS RC.
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. SIMTSO.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
           EXEC SQL INCLUDE SQLCA END-EXEC.
       01  WS-DSN                     PIC X(200).
       01  WS-AUTH                    PIC X(80).
       01  WS-PGM                     PIC X(08).
       01  WS-RC                      PIC S9(04) COMP.
       PROCEDURE DIVISION.
           ACCEPT WS-DSN FROM ENVIRONMENT 'EB_DSN'
           ACCEPT WS-AUTH FROM ENVIRONMENT 'EB_AUTH'
           ACCEPT WS-PGM FROM ENVIRONMENT 'SIM_PGM'
           EXEC SQL CONNECT TO :WS-DSN USER :WS-AUTH END-EXEC
           IF SQLCODE NOT = 0
               DISPLAY 'DATABASE CONNECT FAILED ' SQLERRMC
               STOP RUN 16
           END-IF
           MOVE 0 TO RETURN-CODE
           CALL WS-PGM
           MOVE RETURN-CODE TO WS-RC
           EXEC SQL COMMIT END-EXEC
           MOVE WS-RC TO RETURN-CODE
           STOP RUN.
