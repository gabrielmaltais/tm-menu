#!/usr/bin/env bash
# Barre d'état Claude : ne affiche rien, recopie les quotas du forfait pour tm (~/.config/tm/quota.json)
python3 -I -c '
import json, sys, os
try: d = json.load(sys.stdin)
except Exception: sys.exit()
r = d.get("rate_limits")
if r:
    p = os.path.expanduser("~/.config/tm/quota.json")
    json.dump(dict(r, _t=__import__("time").time()), open(p + ".tmp", "w")); os.replace(p + ".tmp", p)
open(os.path.expanduser("~/.config/tm/statusline.last.json"), "w").write(json.dumps({k: v for k, v in d.items() if k in ("rate_limits", "context_window", "model", "cost")}))
'
