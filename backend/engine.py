"""Read-only daily-bar analysis. No brokerage credentials or order execution."""
import csv
import io
import math
import re
from datetime import date
from collections import defaultdict

def scan(text):
    if len(text)>2_000_000:
        raise ValueError("Input too large")
    reader=csv.DictReader(io.StringIO(text.strip().lstrip("\ufeff")))
    reader.fieldnames=[x.strip().lower() for x in reader.fieldnames or []]
    if not {'symbol','date','open','high','low','close','volume'}.issubset(reader.fieldnames):
        raise ValueError("Expected symbol,date,open,high,low,close,volume")
    grouped=defaultdict(dict)
    for row in reader:
        sym=(row['symbol'] or '').strip().upper()
        day=date.fromisoformat(row['date'])
        o,h,l,c,v=[float(row[k]) for k in ('open','high','low','close','volume')]
        if (not re.fullmatch(r'[A-Z0-9._]{1,18}',sym) or day>date.today()
            or day in grouped[sym] or not all(math.isfinite(x) and 0<x<=1e15 for x in (o,h,l,c,v))
            or not l<=min(o,c)<=max(o,c)<=h):
            raise ValueError("Invalid or duplicate bar")
        grouped[sym][day]=(o,h,l,c,v)
    if not grouped or any(len(b)<6 for b in grouped.values()):
        raise ValueError("Supply at least six dates per symbol")
    results=[]
    prices={}
    for sym,bars in sorted(grouped.items()):
        days=sorted(bars)
        prior=[bars[d] for d in days[-6:-1]]
        last=days[-1]
        _,high,low,close,vol=bars[last]
        prices[sym]={'date':str(last),'close':close}
        prev=prior[-1][3]
        ceiling=max(b[1] for b in prior)
        floor=min(b[2] for b in prior)
        mean=sum(b[3] for b in prior)/5
        ratio=vol/(sum(b[4] for b in prior)/5)
        if close>ceiling: kind='BREAKOUT'
        elif low<=floor<close and close>prev: kind='BOUNCE'
        elif prev<=mean<close: kind='RECLAIM'
        else: continue
        stop=min(low,prev)
        if stop>=close: continue
        results.append(dict(symbol=sym,name=sym,setupType=kind,bias='LONG',
            price=close,entry=close,stopLoss=stop,target=close+2*(close-stop),
            volumeRatio=round(ratio,2),
            note=f'Imported through {last} · {100*(close/prev-1):+.2f}% vs previous close · hypothetical 2R plan'))
    return {'source':'engine','setups':results,'prices':prices,'symbols':len(prices),
            'asOf':min(p['date'] for p in prices.values())}
