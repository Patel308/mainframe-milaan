      *  Tariff table in memory, sorted by type and slab
       01  TARIFF-TABLE.
           05  TAR-COUNT              PIC S9(04) COMP.
           05  TAR-ROW OCCURS 20 TIMES INDEXED BY TAR-IX.
               10  TAR-TYPE           PIC X(01).
               10  TAR-UPTO           PIC S9(07) COMP-3.
               10  TAR-RATE           PIC S9(05)V99 COMP-3.
               10  TAR-FIXED          PIC S9(07)V99 COMP-3.
