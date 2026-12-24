//EBDB2    PROC MEMBER=NONE
//*-------------------------------------------------------------------
//* RUNS ONE DB2 PROGRAM. MEMBER HOLDS THE DSN RUN COMMAND FOR IT.
//*-------------------------------------------------------------------
//RUN      EXEC PGM=IKJEFT01
//STEPLIB  DD DSN=EBILL.LOADLIB,DISP=SHR
//SYSTSPRT DD SYSOUT=*
//SYSOUT   DD SYSOUT=*
//SYSTSIN  DD DSN=EBILL.CNTL(&MEMBER),DISP=SHR
//DATECARD DD DSN=EBILL.WORK.DATECARD,DISP=SHR
