#!/bin/bash
# Publishes an update that every copy of the game picks up the next time it opens.
# Usage, from the project folder:  GODOT=/path/to/godot KEY="/path/to/private-key.pem" tools/publish.sh "What changed"
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}; OUT=../updates; BASE=1
[ -n "${1:-}" ] || { echo "Say what changed"; exit 1; }
N=$(python3 -c "import json,os;p='$OUT/latest.json';print(json.load(open(p))['build']+1 if os.path.exists(p) else $BASE+1)")
python3 - "$1" <<'P'
import sys,re,json
p="scripts/menu.gd";s=open(p).read()
open(p,"w").write(re.sub(r"(?m)^const NEWS := .*$",lambda m:"const NEWS := "+json.dumps(sys.argv[1],ensure_ascii=False),s))
P
"$GODOT" --headless --import >/dev/null 2>&1 || true
python3 tools/same_imports.py
LOG=$("$GODOT" --headless --import 2>&1 || true)
if grep -E 'SCRIPT ERROR|Parse Error' <<<"$LOG"; then echo "The game has errors. Nothing was published."; exit 1; fi
"$GODOT" --headless --export-patch Windows "$(realpath $OUT)/$N.pck" --patches "$(realpath $OUT)/base/$BASE.pck" >/dev/null 2>&1 || true
[ "$(stat -c %s "$OUT/$N.pck" 2>/dev/null || echo 0)" -gt 500 ] || { echo "The update was not made."; exit 1; }
python3 - "$N" "$BASE" "$1" "$OUT" <<'P'
import sys,json,hashlib
n,b,note,o=sys.argv[1:]
json.dump({"build":int(n),"base":int(b),"file":f"{n}.pck","sha256":hashlib.sha256(open(f"{o}/{n}.pck","rb").read()).hexdigest(),"note":note},open(f"{o}/latest.json","w"),indent=1)
P
if [ -n "${KEY:-}" ]; then python3 tools/sign.py --key "$KEY"; else echo "NOT SIGNED YET. Games will ignore this update until you sign it: see tools/sign.py"; fi
echo "Version $N is ready in updates/. Test it, then commit and push to main to send it out."
