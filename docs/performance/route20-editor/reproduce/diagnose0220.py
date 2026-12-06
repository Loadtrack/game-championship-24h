import csv,re,statistics,os,shlex,base64,threading,traceback,datetime
from qa0130 import *
from screen import width,height
from editor_ui import EditorUI
from input import wid,x

out=Path(sys.argv[2]);fixture=Path(sys.argv[3]);pid=sys.argv[4];pack=sys.argv[5] if len(sys.argv)>5 else '/usr/share/ru.prirechny.avtovokzal/resources.pck'
assert (width,height)==(360,800),(width,height)
post=len(sys.argv)>6 and sys.argv[6]=='post'


def warm_editor():
    def fast_touch(xp,yp):
        x('mousemove','--window',wid,xp,yp,'sleep','.06','mousedown','1','sleep','.13','mouseup','1')
    def frame(name):image().save(out.parent/f'{out.name}-{name}.png')
    def saved():return json.loads(guest('cat ~/.local/share/ru.prirechny/avtovokzal/editor-draft.json'))
    def stable(fn,desc):return find(fn,desc,18)
    gui=EditorUI(image,fast_touch,frame,stable)
    gui.assemble(saved);gui.repair();gui.trial();time.sleep(.7)
    for xp in [299,61]:
        fast_touch(xp,509);time.sleep(.4);stable(lambda:ready() or result(),'trial movement settled')
    stable(result,'trial won');frame('won')
    action();gui.opened();gui.back();stable(ready,'returned to #20');frame('returned')

engine=out.with_suffix(out.suffix+'.engine.log')
def target(ext):return Path(str(out)+ext)
win20=[0,2,3,4,1,7,6,5,8]; times=[.8,3.3,5.8,8.3,13.8,17.2,20.6,24,27.4]
def values():return [int(v) for v in re.findall(r'Project FPS: (\d+)',engine.read_text(errors='replace'))]
def waitn(n,deadline):
    while len(values())<n:
        if time.monotonic()>deadline:raise AssertionError(('FPS stream timeout',n,len(values())))
        time.sleep(.02)
def table(ext,cols,rows):
    with target(ext).open('w') as f:
        w=csv.writer(f,lineterminator='\n');w.writerow(cols);w.writerows(rows)

def host(t0,stop,rows):
    # Raw cumulative /proc counters; elapsed relative to Godot's sample boundary.
    while not stop.is_set():
        cpu=Path('/proc/stat').read_text().splitlines()[0].split()[1:9]
        load=Path('/proc/loadavg').read_text().split()[:3]
        psi=re.search(r'some .*total=(\d+)',Path('/proc/pressure/cpu').read_text())[1]
        q=Path(f'/proc/{pid}/stat').read_text().rsplit(')',1)[1].split()
        rows.append([round(time.monotonic()-t0,4),*cpu,*load,psi,q[11],q[12]])
        stop.wait(max(0,t0+len(rows)-time.monotonic()))

z={'utc_start':datetime.datetime.now(datetime.timezone.utc).isoformat(),'attempt':out.name,'valid':False};samples=[];taps=[];stats=[];proc=None;job=None;stop=threading.Event();start=None
try:
    raw=base64.b64encode(fixture.read_bytes()).decode()
    folder='~/.local/share/ru.prirechny/avtovokzal'
    guest(f'mkdir -p {folder}; rm -f {folder}/campaign-1.json {folder}/frame-probe.csv'+(f' {folder}/editor-draft.json' if post else '')+f'; printf %s {shlex.quote(raw)} | base64 -d > {folder}/campaign-0.json')
    command='script -q -f -c '+shlex.quote('/usr/bin/ru.prirechny.avtovokzal --print-fps --main-pack '+shlex.quote(pack))+' /dev/null'
    with engine.open('wb') as f:
        proc=s.Popen([str(b/'guest'),command],stdout=f,stderr=s.STDOUT)
        find(lambda:apppid().isdecimal(),'game pid',25)
        for _ in range(12):
            if newgame() and ready():break
            tap(85,145);time.sleep(1)
        find(lambda:newgame() and ready(),'foreground ready 20',20)
        if post:warm_editor()
        assert not get(19,[])['attempts'].get(ids[19]); time.sleep(5)
        waitn(len(values())+1,time.monotonic()+6)
        start=len(values());t0=time.monotonic()
        job=threading.Thread(target=host,args=(t0,stop,stats),daemon=True);job.start()
        for due,bus in zip(times,win20):
            time.sleep(max(0,t0+due-time.monotonic()))
            layout=levels[19];gw,gh=layout['grid'];step=318/max(gw,gh)
            x,y=layout['buses'][bus]['rear'];x,y=round(180+(x+.5-gw/2)*step),round(548.75+(y+.5-gh/2)*step)
            actual=time.monotonic()-t0;tap(x,y);taps.append([bus+1,due,round(actual,4),round(time.monotonic()-t0,4),x,y])
        waitn(start+30,t0+40)
        z['wall_s']=round(time.monotonic()-t0,4); samples=values()[start:start+30];stop.set()
        assert not get(19,win20)['attempts'].get(ids[19]);find(result,'completed №20',15)
        time.sleep(2)
        target('.frames.csv').write_text(guest(f'cat {folder}/frame-probe.csv'))
        z['valid']=len(samples)==30 and len(stats)>=29
except BaseException as ex:
    z['error']=repr(ex);traceback.print_exc()
finally:
    stop.set()
    if job:job.join(timeout=2)
    if start is not None and not samples:samples=values()[start:start+30]
    if samples:z.update(min=min(samples),median=statistics.median(samples),drops=sum(v<30 for v in samples),count=len(samples))
    table('.csv',['second','fps'],enumerate(samples,1))
    table('.host.csv',['seconds','user','nice','system','idle','iowait','irq','softirq','steal','load1','load5','load15','cpu_psi_some_usec','qemu_utime_ticks','qemu_stime_ticks'],stats)
    table('.input.csv',['bus','scheduled_s','actual_begin_s','actual_end_s','x','y'],taps)
    target('.json').write_text(json.dumps(z,ensure_ascii=False)+'\n');print(z,flush=True)
    if proc:
        if apppid():stop_benchmark_app()
        if proc.poll() is None:proc.terminate()
if not z['valid']:raise SystemExit(1)
