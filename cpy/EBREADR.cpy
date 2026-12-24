      *  Meter reading, 80 bytes, as received every month
       01  READ-REC.
           05  READ-CUST-NO           PIC X(06).
           05  READ-MONTH             PIC X(07).
           05  READ-VALUE             PIC X(07).
           05  FILLER                 PIC X(60).
