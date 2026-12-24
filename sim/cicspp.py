"""Turns EXEC CICS commands into CALLs to the simulator. PC only.
Only the commands this project uses are supported. Anything else stops the build."""
import re,sys
R={'NORMAL':0,'NOTFND':13,'DUPREC':14,'MAPFAIL':36}
s=open(sys.argv[1]).read()
def opt(b,k):
    m=re.search(r'\b'+k+r"\s*\(\s*('[^']*'|[\w-]+)\s*\)",b); return m and m[1]
def tr(m):
    b=' '.join(m[1].split()); v=b.split()[0]; end=m[2]; L=[]
    p=lambda x:L.append('           '+x)
    if b.startswith('SEND MAP'): p("CALL 'SIMSEND' USING");p(f"    BY CONTENT {opt(b,'MAP')} & X'00'");a=opt(b,'FROM');p(f"    BY REFERENCE {a}");p(f"    BY VALUE LENGTH OF {a}")
    elif b.startswith('SEND TEXT'): a=opt(b,'FROM');p("CALL 'SIMTEXT' USING");p(f"    BY REFERENCE {a} BY VALUE LENGTH OF {a}")
    elif v=='RECEIVE':
        if not opt(b,'RESP'): sys.exit(f'RECEIVE MAP needs RESP, because empty input gives MAPFAIL: {b}')
        a=opt(b,'INTO');p("CALL 'SIMRECV' USING");p(f"    BY REFERENCE {a} BY VALUE LENGTH OF {a}");p("MOVE RETURN-CODE TO EIBRESP");p("MOVE 0 TO RETURN-CODE")
    elif v=='XCTL': p("CALL 'SIMXCTL' USING");p(f"    BY CONTENT {opt(b,'PROGRAM')} & X'00'");p("GOBACK")
    elif v=='RETURN':
        if opt(b,'TRANSID'):
            p("CALL 'SIMRETN' USING");p(f"    BY CONTENT {opt(b,'TRANSID')} & X'00'");a=opt(b,'COMMAREA');p(f"    BY REFERENCE {a} BY VALUE {opt(b,'LENGTH') if (opt(b,'LENGTH') or '').isdigit() else 'LENGTH OF '+a}")
        p("GOBACK")
    elif b=='SYNCPOINT': p("CALL 'SIMSYNC'")
    elif b=='SYNCPOINT ROLLBACK': p("CALL 'SIMROLL'")
    elif v=='ASKTIME': p(f"MOVE 0 TO {opt(b,'ABSTIME')}")
    elif v=='FORMATTIME' and opt(b,'YYYYMMDD') and opt(b,'DATESEP')=="'-'": p(f"CALL 'SIMDATE' USING BY REFERENCE {opt(b,'YYYYMMDD')}")
    elif v in('READ','WRITE','REWRITE') and opt(b,'FILE'):
        p("CALL 'SIMFILE' USING");p(f"    BY CONTENT '{v:<8}'");p(f"    BY REFERENCE {opt(b,'INTO') or opt(b,'FROM')} {opt(b,'RIDFLD') or ''}");p("    EIBRESP")
    else: sys.exit(f'UNSUPPORTED: EXEC CICS {b}')
    if opt(b,'RESP'): p(f"MOVE EIBRESP TO {opt(b,'RESP')}")
    return '\n'.join(L).lstrip()+end
s=re.sub(r'EXEC\s+CICS\s+(.*?)\s*END-EXEC(\.?)',tr,s,flags=re.S)
s=re.sub(r'DFHRESP\((\w+)\)',lambda m:str(R[m[1]]),s)
s=s.replace("       LINKAGE SECTION.\n","       LINKAGE SECTION.\n       COPY DFHEIBLK.\n",1).replace("PROCEDURE DIVISION.","PROCEDURE DIVISION USING DFHEIBLK DFHCOMMAREA.",1)
open(sys.argv[2],'w').write(s)
