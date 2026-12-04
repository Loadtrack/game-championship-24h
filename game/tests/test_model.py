import importlib.util, json, pathlib, unittest
spec=importlib.util.spec_from_file_location('v','validate_levels.py')
v=importlib.util.module_from_spec(spec); spec.loader.exec_module(v)
LEVEL_DIR=pathlib.Path(__file__).resolve().parents[1]/'levels'/'campaign'
class GameRulesTests(unittest.TestCase):
 @classmethod
 def setUpClass(cls): cls.level=json.loads((LEVEL_DIR/'level_01.json').read_text(encoding='utf-8'))
 def test_horizontal_bus_is_blocked_by_vertical_bus(self):
  s=v.initial(self.level); self.assertFalse(v.can_exit(s,1,self.level))
 def test_vertical_bus_can_exit(self):
  s=v.initial(self.level); self.assertTrue(v.can_exit(s,0,self.level))
 def test_correct_color_boards_and_fills(self):
  s=v.initial(self.level); n=v.apply(s,0,self.level)
  self.assertEqual(n['q'],2); self.assertFalse(n['b'][0]['platform'])
 def test_wrong_color_does_not_skip_queue(self):
  L=dict(self.level); L['passengers']=[{'id':'p1','color':'red'}]
  s=v.initial(L); n=v.apply(s,0,L)
  self.assertEqual(n['q'],0); self.assertTrue(n['b'][0]['platform'])
 def test_departure_frees_platform_slot(self):
  s=v.initial(self.level); n=v.apply(s,0,self.level)
  self.assertEqual(sum(b['platform'] for b in n['b']),0)
 def test_blocked_move_does_not_change_state(self):
  s=v.initial(self.level); before=v.canon(s)
  self.assertIsNone(v.apply(s,1,self.level)); self.assertEqual(v.canon(s),before)
 def test_platform_full_with_wrong_front_color_is_deadlock(self):
  L=dict(self.level); L['platform_slots']=1; L['passengers']=[{'id':'p1','color':'red'}]
  s=v.initial(L); n=v.apply(s,0,L)
  self.assertEqual(n['q'],0); self.assertEqual(sum(b['platform'] for b in n['b']),1)
  self.assertFalse(any(b['platform'] and b['color']=='red' for b in n['b']))
 def test_invalid_overlap_is_rejected(self):
  L=json.loads(json.dumps(self.level)); L['buses'][1]['x']=3; L['buses'][1]['y']=1; L['buses'][1]['orientation']='vertical'; L['buses'][1]['direction']='down'
  self.assertIn('overlap',v.validate(L))
 def test_out_of_bounds_is_rejected(self):
  L=json.loads(json.dumps(self.level)); L['buses'][0]['x']=99
  self.assertIn('out of bounds',v.validate(L))
 def test_undo_snapshot_restores_previous_state(self):
  import copy
  s=v.initial(self.level); before=copy.deepcopy(s); moved=v.apply(s,0,self.level)
  self.assertNotEqual(v.canon(before),v.canon(moved)); self.assertEqual(v.canon(before),v.canon(copy.deepcopy(before)))
 def test_level_has_bfs_solution(self):
  path,visited=v.solve(self.level); self.assertEqual(path,[0,1]); self.assertGreater(visited,0)
 def test_win_condition_after_all_buses_and_passengers(self):
  s=v.initial(self.level)
  for i in range(len(s['b'])): s=v.apply(s,i,self.level)
  self.assertTrue(v.won(s,self.level))
 def test_all_ten_levels_validate_and_solve(self):
  files=sorted(LEVEL_DIR.glob('*.json')); self.assertGreaterEqual(len(files),10)
  for f in files:
   L=json.loads(f.read_text(encoding='utf-8')); self.assertEqual(v.validate(L),[],f.name)
   self.assertIsNotNone(v.solve(L)[0],f.name)
if __name__=='__main__': unittest.main(verbosity=2)
