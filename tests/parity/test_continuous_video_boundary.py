import sys
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"tools/parity"))
from continuous_reference_video import post_origin_inputs
from common import mesen_section_input_arguments

class ContinuousOriginBoundaryTests(unittest.TestCase):
    def test_only_saved_observation_input_is_omitted(self):
        sections=[{"start":0,"end":0,"buttons":["a"]},
                  {"start":0,"end":82,"buttons":["right","b"]},
                  {"start":83,"end":90,"buttons":["a"]}]
        got=post_origin_inputs(sections)
        self.assertEqual([(r["start"],r["end"]) for r in got],[(1,82),(83,90)])
        self.assertEqual(got[0]["buttons"],["right","b"])
        self.assertEqual(sections[1]["start"],0)
        self.assertEqual(got[1],sections[2])
    def test_idle_origin_does_not_shift_later_actions(self):
        sections=[{"start":26,"end":29,"buttons":["b","right"]}]
        self.assertEqual(post_origin_inputs(sections),sections)
        self.assertEqual(mesen_section_input_arguments(post_origin_inputs(sections),offset=68),
                         mesen_section_input_arguments(sections,offset=68))

if __name__=="__main__":unittest.main()
