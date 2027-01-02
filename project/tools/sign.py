#!/usr/bin/env python3
"""Signs the update in updates/latest.json. Games ignore updates that aren't signed.
  tools/sign.py --key "C:/Users/.../Game Signing Key/private-key.pem"   sign it here
  tools/sign.py --message                                               show the exact text to sign somewhere else
  tools/sign.py --add BASE64                                            put in a signature made somewhere else
  tools/sign.py --check                                                 is it signed properly?
The private key never goes in this folder or on GitHub."""
import base64, hashlib, json, os, re, subprocess, sys, tempfile
here = os.path.dirname(os.path.abspath(__file__)); up = os.path.join(here, "..", "..", "updates"); latest = os.path.join(up, "latest.json")
src = open(os.path.join(here, "..", "scripts", "signed_updates.gd"), encoding="utf-8").read()
game = re.search(r'const GAME := "([^"]+)"', src)[1]; public = re.search(r'(-----BEGIN PUBLIC KEY-----.*?-----END PUBLIC KEY-----)', src, re.S)[1] + "\n"
m = json.load(open(latest, encoding="utf-8")); text = f'{game}\n{m["build"]}\n{m["base"]}\n{m["sha256"]}'.encode()
def good():
    if hashlib.sha256(open(os.path.join(up, m["file"]), "rb").read()).hexdigest() != m["sha256"]: return False
    with tempfile.TemporaryDirectory() as d:
        for n, b in ("p", public.encode()), ("s", base64.b64decode(m.get("sig", ""))), ("t", text): open(os.path.join(d, n), "wb").write(b)
        return subprocess.run(["openssl", "dgst", "-sha256", "-verify", d + "/p", "-signature", d + "/s", d + "/t"], capture_output=True).returncode == 0
what = sys.argv[1] if len(sys.argv) > 1 else ""
if what == "--message": sys.stdout.write(text.decode()); sys.exit()
if what == "--key": m["sig"] = base64.b64encode(subprocess.run(["openssl", "dgst", "-sha256", "-sign", sys.argv[2]], input=text, capture_output=True, check=True).stdout).decode()
elif what == "--add": m["sig"] = sys.argv[2]
elif what != "--check": sys.exit(__doc__)
if not good(): sys.exit("Not signed properly. Don't push this.")
if what != "--check": json.dump(m, open(latest, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
print("Version", m["build"], "of", game, "is signed properly.")
