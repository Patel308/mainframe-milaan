#!/bin/bash
# Builds everything into load/. Run setup.sh once before this.
set -e
cd "$(dirname "$0")"
G=/opt/gixsql
SQL="-I $G/share/gixsql/copy -L$G/lib -lgixsql"
mkdir -p gen load run spool

# Text past column 72 is silently ignored by COBOL, so stop the build instead
if awk 'length($0)>72{print FILENAME" line "FNR": past column 72"; bad=1} END{exit !bad}' \
     src/cobol/*.cbl src/bms/*.bms cpy/*.cpy sim/*.cbl tests/*.cbl; then exit 1; fi

precompile() { $G/bin/gixpp -e -S -I $G/share/gixsql/copy -I cpy -i "$1" -o "$2"; }

echo "Maps";              for m in EBS01 EBS02 EBS03; do python3 sim/bms.py src/bms/$m.bms cpy/$m.cpy; done

echo "Simulator";         cobc -m -o load/simrt.so sim/simrt.c
                          cobc -m -std=ibm -I cpy -o load/SIMFILE.so sim/SIMFILE.cbl
for p in SIMSYNC SIMROLL; do precompile sim/$p.cbl gen/$p.cbl; cobc -m -std=ibm $SQL -o load/$p.so gen/$p.cbl; done
for p in SIMTASK SIMTSO;  do precompile sim/$p.cbl gen/$p.cbl; cobc -x -std=ibm -I cpy $SQL -o load/$p gen/$p.cbl; done

echo "Batch programs";    for p in EBLOAD EBCALC EBVALID; do cobc -m -std=ibm -I cpy -o load/$p.so src/cobol/$p.cbl; done
echo "DB2 programs";      for p in EBBILL EBRPT; do precompile src/cobol/$p.cbl gen/$p.cbl; cobc -m -std=ibm -I cpy $SQL -o load/$p.so gen/$p.cbl; done

echo "Screen programs"
for p in EBMENU EBCUST EBPAY; do
  python3 sim/cicspp.py src/cobol/$p.cbl gen/$p.cic
  if grep -q 'EXEC SQL' gen/$p.cic; then precompile gen/$p.cic gen/$p.cbl; else cp gen/$p.cic gen/$p.cbl; fi
  cobc -m -std=ibm -I cpy $SQL -o load/$p.so gen/$p.cbl
done

echo "Test program";      cobc -x -std=ibm -I cpy -o load/EBCALCT tests/EBCALCT.cbl
echo "Build finished"
