      *****************************************************************
      * PROGRAM : EBCALC  (SUBPROGRAM, CALLED BY EBBILL)
      * PURPOSE : WORK OUT THE ENERGY CHARGE AND THE FIXED CHARGE
      * INPUT   : CALC-TYPE, CALC-UNITS AND THE TARIFF TABLE
      * OUTPUT  : CALC-ENERGY, CALC-FIXED, CALC-STATUS
      * NOTE    : NO FILES AND NO SQL, SO IT IS EASY TO TEST ALONE
      *
      * EXAMPLE : TYPE D, 250 UNITS = 100 X 3 + 150 X 5 = 1050
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EBCALC.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-SLAB-START              PIC S9(07) COMP-3.
       01  WS-SLAB-UNITS              PIC S9(07) COMP-3.
       LINKAGE SECTION.
       COPY EBCALCR.
       COPY EBTARR.
       PROCEDURE DIVISION USING CALC-PARM TARIFF-TABLE.
       0000-MAIN.
           MOVE 0 TO CALC-ENERGY
           MOVE 0 TO CALC-FIXED
           MOVE 0 TO WS-SLAB-START
           SET CALC-NO-TARIFF TO TRUE
           PERFORM 1000-ONE-SLAB
               VARYING TAR-IX FROM 1 BY 1
               UNTIL TAR-IX > TAR-COUNT
           GOBACK.
       1000-ONE-SLAB.
           IF TAR-TYPE(TAR-IX) = CALC-TYPE
               SET CALC-OK TO TRUE
               MOVE TAR-FIXED(TAR-IX) TO CALC-FIXED
               PERFORM 1100-UNITS-IN-SLAB
               COMPUTE CALC-ENERGY = CALC-ENERGY
                   + WS-SLAB-UNITS * TAR-RATE(TAR-IX)
               MOVE TAR-UPTO(TAR-IX) TO WS-SLAB-START
           END-IF.
       1100-UNITS-IN-SLAB.
           EVALUATE TRUE
               WHEN CALC-UNITS <= WS-SLAB-START
                   MOVE 0 TO WS-SLAB-UNITS
               WHEN CALC-UNITS > TAR-UPTO(TAR-IX)
                   COMPUTE WS-SLAB-UNITS =
                       TAR-UPTO(TAR-IX) - WS-SLAB-START
               WHEN OTHER
                   COMPUTE WS-SLAB-UNITS = CALC-UNITS - WS-SLAB-START
           END-EVALUATE.
