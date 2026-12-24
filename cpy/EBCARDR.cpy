      *  Control card: billing month and bill date
      *  Example: 2027-01 2027-01-31
       01  CARD-REC.
           05  CARD-MONTH             PIC X(07).
           05  FILLER                 PIC X(01).
           05  CARD-BILL-DATE.
               10  CARD-BILL-YYYY     PIC X(04).
               10  FILLER             PIC X(01).
               10  CARD-BILL-MM       PIC X(02).
               10  FILLER             PIC X(01).
               10  CARD-BILL-DD       PIC X(02).
           05  FILLER                 PIC X(62).
