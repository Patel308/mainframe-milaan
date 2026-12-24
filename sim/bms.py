import re,sys,json
def parse(path):
    t='';cont=False
    for k,l in enumerate(open(path),1):
        l=l.rstrip('\n')
        if len(l)>72 or (len(l)==72 and l[71]!='X'): sys.exit(f'{path} line {k}: text runs into column 72, split the line')
        c=len(l)>=72 and l[71]!=' '; b=l[:71] if len(l)>=72 else l
        t+= (b.strip() if cont else b).rstrip(); cont=c
        if not c: t+='\n'
    m=None;f=[]
    for l in t.split('\n'):
        g=re.match(r'^(\S*)\s+(DFHM\w+)\s*(.*)$',l)
        if not g: continue
        n,op,a=g.groups()
        if op=='DFHMDI': m=n
        if op=='DFHMDF':
            pos=re.search(r'POS=\((\d+),(\d+)\)',a);ln=int(re.search(r'LENGTH=(\d+)',a).group(1))
            at=re.search(r'ATTRB=(\([^)]*\)|\w+)',a);ini=re.search(r"INITIAL='((?:[^']|'')*)'",a)
            f.append(dict(name=n,row=int(pos[1]),col=int(pos[2]),len=ln,attr=re.findall(r'\w+',at[1]) if at else [],init=ini[1].replace("''","'") if ini else ''))
    return m,f
def copybook(m,f):
    o=[f"       01  {m}I.","           05  FILLER PIC X(12)."]
    for x in f:
        if x['name']:
            n=x['name'];o+=[f"           05  {n}L PIC S9(4) COMP.",f"           05  {n}F PIC X.",f"           05  FILLER REDEFINES {n}F.",f"               10  {n}A PIC X.",f"           05  {n}I PIC X({x['len']})."]
    o+=[f"       01  {m}O REDEFINES {m}I.","           05  FILLER PIC X(12)."]
    for x in f:
        if x['name']: o+=["           05  FILLER PIC X(3).",f"           05  {x['name']}O PIC X({x['len']})."]
    return '\n'.join(o)+'\n'
if __name__=='__main__':
    m,f=parse(sys.argv[1]); open(sys.argv[2],'w').write(copybook(m,f)); json.dump(f,open(f'gen/{m}.json','w'))
