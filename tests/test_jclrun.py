"""The JCL runner alone. These tests need no COBOL and no database."""
import pytest

import helpers  # noqa: F401
import jclrun


@pytest.fixture
def job(tmp_path, monkeypatch, capsys):
    """Run JCL text in an empty folder and return (highest RC, output)."""
    monkeypatch.chdir(tmp_path)

    def go(body):
        (tmp_path / 'T.jcl').write_text("//TEST     JOB (ACCT),'TEST'\n" + body)
        rc = jclrun.submit('T.jcl')
        return rc, capsys.readouterr().out
    return go


SET_RC = """//{0} EXEC PGM=IDCAMS
//SYSPRINT DD SYSOUT=*
//SYSIN DD *
  SET MAXCC = {1}
/*
"""


@pytest.mark.parametrize('line, text', [
    ('//S1 EXEC PGM=IEFBR14,REGION=4M\n', 'EXEC parameter not supported'),
    ('//S1 EXEC PGM=IEFBR14\n//A DD DSN=A.B,DISP=SHR,VOL=SER=X\n', 'DD parameter not supported: VOL'),
    ('//S1 EXEC PGM=IEFBR14\n//A DD DSN=A.B\n', 'DISP is missing'),
    ('//S1 EXEC PGM=IEFBR14\n//A DD DSN=TOOLONGNAME.B,DISP=SHR\n', 'bad dataset name'),
    ('// IF (RC = 0) THEN\n//S1 EXEC PGM=IEFBR14\n', 'ENDIF is missing'),
    ('// ELSE\n', 'ELSE is not supported'),
    ('//S1 EXEC NOPROC\n', 'procedure NOPROC not found'),
])
def test_unsupported_jcl_is_an_error_with_a_line_number(job, line, text):
    rc, out = job(line)
    assert rc == 99 and text in out and 'JCL ERROR, line ' in out


def test_cond_and_if(job):
    rc, out = job(SET_RC.format('S1', 4)
                  + '//S2 EXEC PGM=IEFBR14,COND=(0,NE)\n'          # 0 is not equal to 4: skipped
                  + '//S3 EXEC PGM=IEFBR14,COND=(4,LT)\n'          # 4 is not less than 4: runs
                  + '// IF (RC <= 4) THEN\n//S4 EXEC PGM=IEFBR14\n// ENDIF\n'
                  + '// IF (S1.RC > 4) THEN\n//S5 EXEC PGM=IEFBR14\n// ENDIF\n')
    ran = {l.split()[0]: l.split(None, 2)[2] for l in out.split('\n') if l.startswith('  S')}
    assert ran == {'S1': 'RC=0004', 'S2': 'NOT RUN', 'S3': 'RC=0000', 'S4': 'RC=0000', 'S5': 'NOT RUN'}
    assert rc == 4


def test_failure_stops_later_steps(job):
    rc, out = job(SET_RC.format('S1', 8) + '// IF (RC <= 4) THEN\n//S2 EXEC PGM=IEFBR14\n// ENDIF\n')
    assert rc == 8 and 'NOT RUN' in out


COPY = """//{0} EXEC PGM=IEBGENER
//SYSPRINT DD SYSOUT=*
//SYSIN DD DUMMY
//SYSUT1 DD *
{1}
/*
//SYSUT2 DD DSN={2},DISP=(NEW,CATLG),DCB=(RECFM=FB,LRECL=80)
"""


def test_sort_keeps_order_of_equal_keys(job):
    rc, _ = job(COPY.format('S1', 'B1\nA1\nB2\nA2', 'T.IN') + """//S2 EXEC PGM=SORT
//SYSOUT DD SYSOUT=*
//SORTIN DD DSN=T.IN,DISP=SHR
//SORTOUT DD DSN=T.OUT,DISP=(NEW,CATLG),DCB=(RECFM=FB,LRECL=80)
//SYSIN DD *
  SORT FIELDS=(1,1,CH,A),EQUALS
/*
""")
    data = open('run/dsn/T.OUT', 'rb').read()
    assert rc == 0 and len(data) == 320
    assert jclrun.to_lines(data, 80) == ['A1', 'A2', 'B1', 'B2']


def test_new_dataset_must_not_exist(job):
    rc, out = job(COPY.format('S1', 'A', 'T.IN') + COPY.format('S2', 'B', 'T.IN'))
    assert rc == 99 and 'already exists' in out


def test_gdg_generations_and_limit(job):
    define = """//S1 EXEC PGM=IDCAMS
//SYSPRINT DD SYSOUT=*
//SYSIN DD *
  DEFINE GDG (NAME(T.ARCH) LIMIT(2) SCRATCH)
/*
"""
    assert job(define)[0] == 0
    for text in ('ONE', 'TWO', 'THREE'):
        assert job(COPY.format('S1', text, 'T.ARCH(+1)'))[0] == 0
    assert jclrun.Catalog().items['T.ARCH']['gens'] == ['G0002V00', 'G0003V00']
    rc, _ = job("""//S1 EXEC PGM=IEBGENER
//SYSPRINT DD SYSOUT=*
//SYSIN DD DUMMY
//SYSUT1 DD DSN=T.ARCH(0),DISP=SHR
//SYSUT2 DD DSN=T.COPY,DISP=(NEW,CATLG),DCB=(RECFM=FB,LRECL=80)
""")
    assert rc == 0
    assert jclrun.to_lines(open('run/dsn/T.COPY', 'rb').read(), 80) == ['THREE']


def test_delete_of_missing_dataset_gives_8(job):
    rc, out = job('//S1 EXEC PGM=IDCAMS\n//SYSPRINT DD SYSOUT=*\n//SYSIN DD *\n  DELETE NOT.THERE\n/*\n')
    assert rc == 8


def test_project_jobs_have_no_jcl_errors():
    for name in ('EBINIT', 'EBMONTH'):
        assert jclrun.parse_job(f'src/jcl/{name}.jcl')[0] == name
