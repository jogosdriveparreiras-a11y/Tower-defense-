"""Round-trip and mutation tests; never modify the production catalog or Google Sheet."""
import copy, importlib.util, json, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location("balance_sheet",ROOT/"scripts/balance-sheet.py")
b=importlib.util.module_from_spec(spec);spec.loader.exec_module(b)
class BalanceSheet(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.src=b.DATA.read_text();cls.eng=b.ENGINE.read_text()
        cls.d=b.data_read(cls.src);cls.r=b.read_rules(cls.eng)
        cls.tabs=b.export_tables(cls.d,cls.r)
    def test_live_snapshot_roundtrip(self):
        d,r=b.read_tables(json.loads(b.SNAP.read_text())["tabs"],self.d,self.r)
        self.assertEqual(self.src,b.patch_data(self.src,self.d,d))
        self.assertEqual(self.eng,b.patch_engine(self.eng,self.r,r))
    def test_tunable_change_and_key_based_sort(self):
        t=copy.deepcopy(self.tabs)
        t["Heróis"][1][1+b.HERO.index("dodge")]=18
        t["Heróis"][1:]=reversed(t["Heróis"][1:])
        row=next(row for row in t["Regras"][1:] if row[1]=="BURN_PCT");row[3]=4.5
        row=next(row for row in t["Regras"][1:] if row[1]=="BLOCK_DIVISOR");row[3]=2.5
        row=next(row for row in t["Manobras"][1:] if row[:2]==["pistol",1]);row[2+b.SKILL.index("cost")]=1.5
        d,r=b.read_tables(t,self.d,self.r)
        self.assertEqual(d["HEROES"]["krystal"]["dodge"],18)
        self.assertEqual(d["BURN_PCT"],4.5)
        self.assertEqual(d["SKILLS"]["pistol"]["cost"],1.5)
        self.assertEqual(d["SKILLS"]["pistol"]["ranks"][0]["cost"],1.5)
        self.assertEqual(b.data_read(b.patch_data(self.src,self.d,d)),d)
        self.assertEqual(b.read_rules(b.patch_engine(self.eng,self.r,r)),r)
    def test_all_engine_selectors_roundtrip(self):
        for key,value in self.r.items():
            with self.subTest(key=key):
                rr=dict(self.r);rr[key]=value+1
                self.assertEqual(b.read_rules(b.patch_engine(self.eng,self.r,rr)),rr)
    def test_duplicate_invalid_value_rejected(self):
        t=copy.deepcopy(self.tabs);t["Heróis"].append(t["Heróis"][1])
        with self.assertRaises(ValueError):b.read_tables(t,self.d,self.r)
        t=copy.deepcopy(self.tabs);t["Heróis"][1][1+b.HERO.index("dodge")]=-1
        with self.assertRaises(ValueError):b.read_tables(t,self.d,self.r)
if __name__=="__main__":unittest.main()
