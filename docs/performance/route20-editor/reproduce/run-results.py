from pathlib import Path
import sys,csv,json,statistics
p=Path(sys.argv[1]); print('| № | Версия | Мин. | Медиана | <30 | CPU хоста | Steal | CPU PSI some | Касания |');print('|---|---|---:|---:|---:|---:|---:|---:|---|')
for path in sorted(p.glob('*.json')):
 z=json.loads(path.read_text()); k=path.stem; i,version=k.split('-',1); host=list(csv.DictReader((p/(k+'.host.csv')).open()))
 cpu=steal=psi='—'; drops='—';
 if len(host)>1:
  a,b=host[0],host[-1]; d=lambda k:int(b[k])-int(a[k]); t=float(b['seconds'])-float(a['seconds']); total=sum(d(k) for k in 'user nice system idle iowait irq softirq steal'.split());cpu=f'{100*(total-d("idle")-d("iowait")-d("steal"))/total:.1f}%';steal=f'{100*d("steal")/total:.2f}%';psi=f'{d("cpu_psi_some_usec")/t/1e4:.1f}%'
 if z.get('valid'): drops=f'{z["drops"]}/30'
 f=p.name+'/'+k
 print(f'| [{i}]({f}.csv) | {version} | {z.get("min","—")} | {z.get("median","—")} | {drops} | [{cpu}]({f}.host.csv) | {steal} | {psi} | [CSV]({f}.input.csv) |')
