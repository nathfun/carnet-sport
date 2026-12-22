import json, time, urllib.request
UA = {'User-Agent': 'AntaresApp/1.0 (https://github.com/nathfun/carnet-sport) recipe photo picker'}
def get(u, js=True, n=3):
    for k in range(n):
        try:
            d = urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=30).read(); return json.loads(d) if js else d
        except Exception as e: err = e; time.sleep(3 * (k + 1))
    print('  échec', u[:110], err, flush=True); return None
