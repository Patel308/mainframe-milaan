"""Screens, driven like a user would: type fields, press a key, read the screen."""
import subprocess

import pytest
from helpers import message, run, sql
from term import T

ENTER, PF3, PF5, PF12 = "'", '3', '5', '@'


@pytest.fixture(autouse=True)
def clean_start(monkeypatch):
    monkeypatch.setenv('SIM_DATE', '2027-02-05')
    rc, out = run('init')
    assert rc == 0, out
    sql("INSERT INTO BILL VALUES ('100001','2027-02',1250,1330,80,240,50,0,290,'2027-02-28','2027-03-15','U',' ')")
    sql("INSERT INTO BILL VALUES ('100001','2027-01',1000,1250,250,1050,50,0,1100,'2027-01-31','2027-02-15','U',' ')")


def test_menu():
    t = T('EBMN')
    t.go(ENTER, {'OPT': '9'}); assert message(t) == 'EB001E ENTER 1 OR 2'
    t.go(ENTER, {}); assert message(t) == 'EB001E ENTER 1 OR 2'
    t.go(ENTER, {'OPT': '1'}); assert t.map == 'EBM02'
    t.go(PF3); assert t.map == 'EBM01'
    t.go(ENTER, {'OPT': '2'}); assert t.map == 'EBM03'
    t.go(PF3)
    t.go(PF3); assert t.trn is None and 'SESSION ENDED' in t.screen()


def test_view_customer():
    t = T('EBCU')
    t.go(ENTER, {'CUSTNO': '100001'})
    assert message(t) == 'EB003I CUSTOMER FOUND'
    assert 'ASHA VERMA' in t.screen() and '0001000' in t.screen() and ' ACTIVE' in t.screen()
    t.go(ENTER, {'CUSTNO': '100006'}); assert 'INACTIVE' in t.screen()
    t.go(ENTER, {'CUSTNO': '555555'}); assert message(t) == 'EB004E CUSTOMER NOT FOUND'
    t.go(ENTER, {}); assert message(t) == 'EB006E NOTHING ENTERED'
    t.go(ENTER, {'CUSTNO': '12AB'}); assert message(t) == 'EB007E CUSTOMER NUMBER MUST BE 6 DIGITS'


def test_add_customer():
    new = {'CUSTNO': '100008', 'CNAME': 'NEHA SINGH', 'CTYPE': 'D', 'CSTART': '250'}
    t = T('EBCU')
    t.go(PF5, {**new, 'CNAME': ''}); assert message(t) == 'EB020E NAME IS MISSING'
    t.go(PF5, {**new, 'CTYPE': 'Z'}); assert message(t) == 'EB021E TYPE MUST BE D OR C'
    t.go(PF5, {**new, 'CSTART': 'XX'}); assert message(t) == 'EB022E START READING MUST BE A NUMBER'
    t.go(ENTER, {'CUSTNO': '100008'}); assert message(t) == 'EB004E CUSTOMER NOT FOUND'
    t.go(PF5, new); assert message(t) == 'EB023I CUSTOMER ADDED'
    t.go(PF5, {**new, 'CNAME': 'SOMEONE ELSE'}); assert message(t) == 'EB024E CUSTOMER NUMBER ALREADY EXISTS'
    t = T('EBCU')
    t.go(ENTER, {'CUSTNO': '100008'})
    assert 'NEHA SINGH' in t.screen() and '0000250' in t.screen()


def status(month):
    return sql(f"SELECT BILL_STATUS FROM BILL WHERE CUST_NO='100001' AND BILL_MONTH='{month}'")[0][0]


def test_pay_oldest_first_and_only_after_pf5():
    t = T('EBPY')
    t.go(ENTER, {'CUSTNO': '100001'})
    assert '2027-01' in t.screen() and '1,100.00' in t.screen() and status('2027-01') == 'U'
    t.go(PF5); assert message(t) == 'EB011I PAYMENT RECORDED'
    assert (status('2027-01'), status('2027-02')) == ('P', 'U')
    assert sql('SELECT * FROM PAYMENT') == [('100001', '2027-01', '2027-02-05', '1100.00')]
    t.go(PF5); assert message(t) == 'EB017E SHOW A BILL FIRST WITH ENTER'
    assert status('2027-02') == 'U'
    t.go(ENTER, {'CUSTNO': '100001'}); assert '290.00' in t.screen()
    t.go(PF5)
    t.go(ENTER, {'CUSTNO': '100001'}); assert message(t) == 'EB012I NO UNPAID BILL'


def test_cancel():
    t = T('EBPY')
    t.go(ENTER, {'CUSTNO': '100001'})
    t.go(PF12); assert message(t) == 'EB014I CANCELLED, NOTHING WAS PAID'
    t.go(PF5); assert message(t) == 'EB017E SHOW A BILL FIRST WITH ENTER'
    assert status('2027-01') == 'U' and sql('SELECT * FROM PAYMENT') == []


def test_customer_changed_before_pf5():
    t = T('EBPY')
    t.go(ENTER, {'CUSTNO': '100001'})
    t.go(PF5, {'CUSTNO': '100002'}); assert message(t) == 'EB018E CUSTOMER CHANGED, PRESS ENTER FIRST'
    assert sql('SELECT * FROM PAYMENT') == []


def test_failed_update_also_undoes_the_payment():
    """If the second of the two changes fails, the first must not stay."""
    t = T('EBPY')
    t.go(ENTER, {'CUSTNO': '100001'})
    sql("ALTER TABLE BILL ADD CONSTRAINT NOPAY CHECK (BILL_STATUS <> 'P')")
    t.go(PF5); assert message(t) == 'EB013E DATABASE ERROR, NOTHING WAS PAID'
    assert status('2027-01') == 'U' and sql('SELECT * FROM PAYMENT') == []


def test_bill_paid_by_someone_else_meanwhile():
    t = T('EBPY')
    t.go(ENTER, {'CUSTNO': '100001'})
    # another user pays the same bill while it is on this screen
    sql("UPDATE BILL SET BILL_STATUS='P' WHERE CUST_NO='100001' AND BILL_MONTH='2027-01'")
    t.go(PF5); assert message(t) == 'EB019E BILL WAS ALREADY PAID'
    assert sql('SELECT * FROM PAYMENT') == []


def test_typed_session_like_the_demo():
    """The real terminal, fed with the same keys a user types in docs/DEMO.md."""
    keys = ['1', '',                              # menu: customers
            '100001', '', '', '', '',             # view: number, three empty fields, Enter
            '', '', '', '', '3',                  # PF3 back to the menu
            '2', '',                              # menu: payment
            '100001', '',                         # show the bill
            '', '5',                              # PF5 pays it
            '', '3', '', '3']                     # menu, then the end
    r = subprocess.run(['./run.sh', 'online', '2027-02-05'], input='\n'.join(keys) + '\n',
                       capture_output=True, text=True, timeout=50)
    assert r.returncode == 0, r.stdout + r.stderr
    for text in ('CUSTOMER FOUND', 'ASHA VERMA', '1,100.00', 'PAYMENT RECORDED', 'SESSION ENDED'):
        assert text in r.stdout, text
    assert sql('SELECT * FROM PAYMENT') == [('100001', '2027-01', '2027-02-05', '1100.00')]
