"""Shared by the tests. Run them with ./run.sh test"""
import glob
import os
import subprocess
import sys
from decimal import Decimal

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'sim')


def run(*args):
    """Run ./run.sh and return (return code, output)."""
    r = subprocess.run(['./run.sh', *args], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(r.stdout)
    return r.returncode, r.stdout


def sql(query):
    """Run a query and return rows of text values."""
    env = {**os.environ, 'PGPASSWORD': os.environ['EB_AUTH'].split('.', 1)[1]}
    r = subprocess.run(['psql', '-h', 'localhost', '-U', 'ebill', '-d', 'ebill', '-qtA', '-v', 'ON_ERROR_STOP=1', '-c', query],
                       env=env, capture_output=True, text=True)
    assert r.returncode == 0, r.stderr
    return [tuple(line.split('|')) for line in r.stdout.splitlines()]


def bills(month):
    rows = sql(f"SELECT CUST_NO, UNITS, AMOUNT, LATE_FEE, HIGH_FLAG FROM BILL WHERE BILL_MONTH='{month}' ORDER BY 1")
    return {r[0]: (int(r[1]), Decimal(r[2]), Decimal(r[3]), r[4].strip()) for r in rows}


def newest(pattern):
    """Text of the newest spool file that matches."""
    files = sorted(glob.glob(f'spool/JOB*/{pattern}'))
    assert files, f'no spool file {pattern}'
    return open(files[-1]).read()


def message(term):
    return term.screen().split('\n')[22].strip()
