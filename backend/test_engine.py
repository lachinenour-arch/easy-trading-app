import unittest
from engine import scan

bars="symbol,date,open,high,low,close,volume\n"+''.join(f"ABC,2025-01-0{i},10,11,9,10,100\n" for i in range(1,6))
class PythonEngine(unittest.TestCase):
    def test_breakout(self):
        result=scan(bars+'ABC,2025-01-06,10,13,10,12,200')
        s=result['setups'][0]
        self.assertEqual((s['setupType'],s['volumeRatio'],s['target']),('BREAKOUT',2,16))
    def test_no_match(self):
        self.assertEqual(scan(bars+'ABC,2025-01-06,10,11,9,10,100')['setups'],[])
    def test_reject(self):
        for line in ('','ABC,2025-01-05,10,12,9,11,100','ABC,2025-01-06,10,11,9,12,100','ABC,2025-01-06,10,11,9,nan,100'):
            with self.assertRaises(ValueError): scan(bars+line)
