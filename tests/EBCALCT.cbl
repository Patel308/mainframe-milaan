      *****************************************************************
      * TEST DRIVER FOR EBCALC: 6 UNIT VALUES FOR BOTH TYPES
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EBCALCT.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY EBTARR.
       COPY EBCALCR.
      *    0, 100, 101, 300, 301 AND 501 UNITS
       01  TEST-UNITS-LIST            PIC X(24)
               VALUE '000001000101030003010501'.
       01  FILLER REDEFINES TEST-UNITS-LIST.
           05  TEST-UNITS             PIC 9(04) OCCURS 6 TIMES.
       01  WS-SUB                     PIC S9(04) COMP.
       01  WS-UNITS-OUT               PIC ZZZ9.
       01  WS-TOTAL                   PIC S9(09)V99 COMP-3.
       01  WS-TOTAL-OUT               PIC ZZZZ9.99.
       PROCEDURE DIVISION.
       0000-MAIN.
           MOVE 6 TO TAR-COUNT
           MOVE 'C' TO TAR-TYPE(1) TAR-TYPE(2) TAR-TYPE(3)
           MOVE 'D' TO TAR-TYPE(4) TAR-TYPE(5) TAR-TYPE(6)
           MOVE 100 TO TAR-UPTO(1) TAR-UPTO(4)
           MOVE 300 TO TAR-UPTO(2) TAR-UPTO(5)
           MOVE 9999999 TO TAR-UPTO(3) TAR-UPTO(6)
           MOVE 6 TO TAR-RATE(1)
           MOVE 8 TO TAR-RATE(2)
           MOVE 10 TO TAR-RATE(3)
           MOVE 3 TO TAR-RATE(4)
           MOVE 5 TO TAR-RATE(5)
           MOVE 7 TO TAR-RATE(6)
           MOVE 100 TO TAR-FIXED(1) TAR-FIXED(2) TAR-FIXED(3)
           MOVE 50 TO TAR-FIXED(4) TAR-FIXED(5) TAR-FIXED(6)
           MOVE 'D' TO CALC-TYPE
           PERFORM 1000-ONE-TEST
               VARYING WS-SUB FROM 1 BY 1 UNTIL WS-SUB > 6
           MOVE 'C' TO CALC-TYPE
           PERFORM 1000-ONE-TEST
               VARYING WS-SUB FROM 1 BY 1 UNTIL WS-SUB > 6
           MOVE 'X' TO CALC-TYPE
           CALL 'EBCALC' USING CALC-PARM TARIFF-TABLE
           IF CALC-NO-TARIFF
               DISPLAY 'X NO TARIFF'
           END-IF
           STOP RUN.
       1000-ONE-TEST.
           MOVE TEST-UNITS(WS-SUB) TO CALC-UNITS WS-UNITS-OUT
           CALL 'EBCALC' USING CALC-PARM TARIFF-TABLE
           COMPUTE WS-TOTAL = CALC-ENERGY + CALC-FIXED
           MOVE WS-TOTAL TO WS-TOTAL-OUT
           DISPLAY CALC-TYPE ' ' WS-UNITS-OUT ' ' WS-TOTAL-OUT.
