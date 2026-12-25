import re
o=open('/mnt/project-files/mocks/build-15-nav/earlier.html').read()
L=o.split('\n')
def cut(a,b): i=o.index(a); return o[i:o.index(b,i)]
def line(p):
    m=[l for l in L if l.startswith(p)]; assert len(m)==1,(p,len(m)); return m[0]
root=cut(':root{','*{box-sizing')
base=cut('*{box-sizing','body{margin')+cut('button{font:inherit','\n/* the page around')
pickcss='\n'.join(l for l in L if l.startswith('.pick'))
dev=cut('/* device */','/* calmer header */')
dev=re.sub(r'\n/\* iPad.*','',dev,flags=re.S)
dev=dev.replace('width:402px;height:874px;','width:100%;height:100%;').replace('box-shadow:0 0 0 9px #15110f,0 30px 60px -20px rgba(40,25,5,.45);','').replace('transform-origin:0 0;','')
dev=dev.replace('bottom:94px;height:340px','bottom:94px;height:44%').replace('#mira.tall{height:690px}','#mira.tall{height:calc(100% - 104px)}').replace('display:grid;grid-template-columns:1fr auto 1fr;align-items:center;padding:0 16px}\n#top>:last-child{justify-self:end}','display:flex;align-items:center;gap:8px;padding:0 16px}')
assert 'gap:8px;padding:0 16px}' in dev
mira=cut('<section id="mira"','<nav id="nav"')
shared='\n'.join([cut('const P=','const TODAY'),"const TODAY='2026-12-21';",line('let n=0;const E'),line('const PROJ='),cut('const LIST=','\nconst on=')])
inner='\n'.join([line('const on='),line('const tabs='),line('const evRow='),line('const tick='),line('const todos='),line('const habits='),line('const trackers='),line('const pageView=').replace("S.pageLines[S.day]||[]","S.pageLines[S.day]||[]"),cut('function weekView','function planner'),cut('function inbox','/* Mira */'),cut('function ctx','let tt;')+line('let tt;function say')])
x="near.find(e=>wd(e.day)!=='Friday')";assert x in inner
inner=inner.replace(x,"near.find(e=>wd(e.day)!=='Friday'&&(e.day>TODAY||e.day===TODAY&&e.at+e.len>NOW[S.time]))")
T=open('/tmp/w/one.html').read()
for k,v in dict(ROOT=root,BASE=base,PICK=pickcss,DEV=dev,MIRA=mira,SHARED=shared,INNER=inner).items():
    assert T.count('@@'+k+'@@')>=1,k; T=T.replace('@@'+k+'@@',v)
open('/mnt/project-files/mocks/build-15-nav/index.html','w').write(T)
