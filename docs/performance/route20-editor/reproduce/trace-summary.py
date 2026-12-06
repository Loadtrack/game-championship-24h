from pathlib import Path
from collections import Counter
import csv,sys,statistics
p=Path(sys.argv[1]); keys=['interval_us','render_span_us','dispatch_gd_us','parking_gd_us','viewport_cpu_ms','viewport_gpu_ms','draw_calls']
def q(values, x):
 if not values:return None
 v=sorted(values); return round(v[max(0,min(len(v)-1,int(len(v)*x+.5)-1))],3)
for path in sorted(p.glob('*.frames.csv')):
 a=list(csv.DictReader(path.open())); print(path.name,'rows',len(a));
 print('editor (exists, visible, process enabled, ticks accumulated, board draws accumulated):',Counter(tuple(r[k] for k in ('editor_exists','editor_visible','editor_processing','editor_ticks_total','editor_draws_total')) for r in a))
 a=[r for r in a[1:] if int(r['interval_us'])>0 and (path.name.startswith('cold') or r['editor_exists']=='1')]
 # Skip the first ordinary frame after the diagnostic-only UI excursion.
 a=a[1:]
 for phase in ('all','idle','parking_exit','arrival','boarding','departure'):
  rows=[r for r in a if r['phase']==phase or phase=='all'];
  summary=[[q([float(r[k]) for r in rows],x) for x in (.5,.95)] for k in keys]; print(phase,len(rows),sum(int(r['interval_us'])>33333 for r in rows),*summary)
