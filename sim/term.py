"""Terminal for the CICS simulation. PC only.
Every key press starts a new process, so nothing stays in memory between screens."""
import json,os,subprocess,struct
CUSTMAST='run/dsn/EBILL.VSAM.CUSTMAST'
KEYS={'':"'",'3':'3','5':'5','12':'@'}
TR={'EBMN':'EBMENU','EBCU':'EBCUST','EBPY':'EBPAY'}
P=lambda n:'run/'+n
def rd(n):
    try: return open(P(n),'rb').read()
    except FileNotFoundError: return None
def rm(n):
    if os.path.exists(P(n)): os.unlink(P(n))
class T:
    def __init__(s,trn):
        for n in('comm','map.in'): rm(n)
        s.trn=trn; s.turns=0; s.go("'")
    def go(s,aid,vals={}):
        if vals is not None and getattr(s,'map',None) in(None,'TEXT') : pass
        elif s.turns:
            f=json.load(open(f'gen/{s.map}.json')); b=bytes(12)
            for x in f:
                if x['name']:
                    v=vals.get(x['name'],'')[:x['len']]
                    if v and 'NUM' in x['attr']: v=v.strip().rjust(x['len'],'0')   # BMS does this for NUM fields
                    b+=struct.pack('>h',len(v))+b'\0'+(v.encode().ljust(x['len']) if v else bytes(x['len']))
            open(P('map.in'),'wb').write(b)
        pgm=TR[s.trn]
        while pgm:
            for n in('next.pgm','next.trn'): rm(n)
            r=subprocess.run(['load/SIMTASK'],env={**os.environ,'SIM_PGM':pgm,'SIM_AID':aid,'SIM_TRN':s.trn,'COB_LIBRARY_PATH':'load:/opt/gixsql/lib','LD_LIBRARY_PATH':'/opt/gixsql/lib','COB_PRE_LOAD':'simrt','DD_CUSTMAST':CUSTMAST},capture_output=True,text=True)
            assert r.returncode==0,r.stderr+r.stdout
            n=rd('next.pgm'); pgm=n.decode().strip() if n else None
            if n: rm('comm')
        t=rd('next.trn'); s.trn=t.decode() if t else None; s.map=rd('map.name').decode(); s.turns+=1
    def screen(s):
        o=rd('map.out')
        if s.map=='TEXT': return o.decode().rstrip()
        g=[[' ']*80 for _ in range(24)]; p=12
        for x in json.load(open(f'gen/{s.map}.json')):
            v=x['init']
            if x['name']:
                d=o[p+3:p+3+x['len']].replace(b'\0',b' ').decode(); p+=3+x['len']; v=d if d.strip() else v
            for i,c in enumerate(v): g[x['row']-1][x['col']+i]=c
        return '\n'.join(''.join(r).rstrip() for r in g)

if __name__=='__main__':
    t=T('EBMN')
    while True:
        print('\033[2J\033[H'+t.screen())
        if not t.trn: break
        v={}
        for x in json.load(open(f'gen/{t.map}.json')):
            if x['name'] and 'UNPROT' in x['attr']: v[x['name']]=input(f"{x['name']}: ").upper()
        k=input('Key (Enter, 3=PF3, 5=PF5, 12=PF12): ').strip()
        while k not in KEYS: k=input('Use Enter, 3, 5 or 12: ').strip()
        t.go(KEYS[k],v)
