      *  Parameters for the subprogram EBCALC
       01  CALC-PARM.
           05  CALC-TYPE              PIC X(01).
           05  CALC-UNITS             PIC S9(07) COMP-3.
           05  CALC-ENERGY            PIC S9(09)V99 COMP-3.
           05  CALC-FIXED             PIC S9(07)V99 COMP-3.
           05  CALC-STATUS            PIC X(01).
               88  CALC-OK            VALUE '0'.
               88  CALC-NO-TARIFF     VALUE '1'.
