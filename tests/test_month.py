"""January and February from start to finish, compared with section 7 of the master prompt.
The tests in this file run in order and build on each other."""
from decimal import Decimal as D

import pytest
from helpers import bills, message, newest, run, sql
from term import T

JAN = {'100001': (250, D(1100), D(0), ''), '100002': (100, D(350), D(0), ''),
       '100003': (400, D(3300), D(0), ''), '100004': (0, D(50), D(0), '')}
FEB = {'100001': (80, D(290), D(0), ''), '100002': (300, D(1400), D(50), 'H'),
       '100003': (400, D(3300), D(0), ''), '100004': (101, D(355), D(0), ''),
       '100005': (50, D(200), D(0), ''), '100007': (501, D(2757), D(0), '')}


def everything():
    return sql('SELECT * FROM BILL ORDER BY 1, 2') + sql('SELECT * FROM PAYMENT ORDER BY 1, 2')


def totals():
    """Read the total lines of the newest report."""
    found = {}
    for line in newest('*.REPORT1.txt').split('\n'):
        for name in ('TOTAL BILLS', 'TOTAL UNITS', 'TOTAL REJECTS', 'TOTAL AMOUNT', 'UNPAID, ALL MONTHS'):
            if line.startswith(name):
                found[name] = D(line[30:].strip().replace(',', ''))
    return found


@pytest.fixture(scope='module', autouse=True)
def clean_start():
    rc, out = run('init')
    assert rc == 0, out


def test_customers_are_loaded():
    assert '00007' in newest('*.LOAD.SYSOUT.txt')


def test_january():
    rc, out = run('month', '2027-01', '2027-01-31')
    assert rc == 4, out                           # 4 because some readings are rejected
    assert bills('2027-01') == JAN
    assert totals() == {'TOTAL BILLS': 4, 'TOTAL UNITS': 750, 'TOTAL REJECTS': 5, 'TOTAL AMOUNT': 4800, 'UNPAID, ALL MONTHS': 4800}
    assert sql("SELECT DISTINCT BILL_DATE, DUE_DATE FROM BILL") == [('2027-01-31', '2027-02-15')]


def test_january_rejects():
    report = newest('*.REPORT1.txt')
    for customer, reason in [('100001', 'SECOND READING FOR CUSTOMER'), ('100005', 'LOWER THAN PREVIOUS READING'),
                             ('100006', 'CUSTOMER INACTIVE'), ('100007', 'READING NOT NUMERIC'), ('999999', 'CUSTOMER NOT FOUND')]:
        assert any(l.startswith(customer) and l.rstrip().endswith(reason) for l in report.split('\n')), (customer, reason)


def test_january_again_changes_nothing():
    before = everything()
    rc, _ = run('month', '2027-01', '2027-01-31')
    assert rc == 4 and everything() == before
    assert totals()['TOTAL REJECTS'] == 5


def test_pay_january_on_the_screen_except_100002(monkeypatch):
    monkeypatch.setenv('SIM_DATE', '2027-02-05')
    for customer in ('100001', '100003', '100004'):
        t = T('EBPY')
        t.go("'", {'CUSTNO': customer})
        t.go('5')
        assert message(t) == 'EB011I PAYMENT RECORDED'
    assert sql('SELECT CUST_NO, PAID_DATE, AMOUNT FROM PAYMENT ORDER BY 1') == [
        ('100001', '2027-02-05', '1100.00'), ('100003', '2027-02-05', '3300.00'), ('100004', '2027-02-05', '50.00')]


def test_february():
    rc, out = run('month', '2027-02', '2027-02-28')
    assert rc == 0, out
    assert bills('2027-02') == FEB
    assert totals() == {'TOTAL BILLS': 6, 'TOTAL UNITS': 1432, 'TOTAL REJECTS': 0, 'TOTAL AMOUNT': 8302, 'UNPAID, ALL MONTHS': 8652}


def test_both_months_again_change_nothing():
    before = everything()
    assert run('month', '2027-02', '2027-02-28')[0] == 0
    assert run('month', '2027-01', '2027-01-31')[0] == 4
    assert everything() == before


def test_wrong_month_is_rejected():
    """February readings with a January card: nothing may be billed."""
    before = everything()
    run('month', '2027-02', '2027-02-28')         # leaves the February readings in the input dataset
    import jclrun
    text = open('src/jcl/EBMONTH.jcl').read()     # its card says January
    open('run/WRONG.jcl', 'w').write(text)
    assert jclrun.submit('run/WRONG.jcl') == 4
    assert newest('*.REPORT1.txt').count('WRONG MONTH') == 6
    assert everything() == before


def test_a_database_problem_saves_nothing_and_stops_the_job():
    assert run('init')[0] == 0
    sql('DELETE FROM TARIFF')
    rc, out = run('month', '2027-01', '2027-01-31')
    assert rc == 12 and bills('2027-01') == {}
    assert [l.split()[-2:] for l in out.split('\n') if 'REPORT.RUN' in l or 'ARCHIVE' in l] == [['NOT', 'RUN']] * 2
