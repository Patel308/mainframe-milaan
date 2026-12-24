"""EBCALC alone: every slab boundary, both customer types."""
import os
import subprocess
from decimal import Decimal

import helpers  # noqa: F401  (moves to the project folder)

EXPECTED = {
    'D': {0: 50, 100: 350, 101: 355, 300: 1350, 301: 1357, 501: 2757},
    'C': {0: 100, 100: 700, 101: 708, 300: 2300, 301: 2310, 501: 4310},
}


def test_every_slab_boundary():
    r = subprocess.run(['load/EBCALCT'], env={**os.environ, 'COB_LIBRARY_PATH': 'load'}, capture_output=True, text=True)
    assert r.returncode == 0, r.stdout + r.stderr
    *lines, last = r.stdout.strip().split('\n')
    got = {'D': {}, 'C': {}}
    for line in lines:
        kind, units, amount = line.split()
        got[kind][int(units)] = Decimal(amount)
    assert got == EXPECTED
    assert last.strip() == 'X NO TARIFF'
