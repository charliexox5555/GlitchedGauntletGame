"""Send a lobby V5 build script to Studio as a model asset (the lobby_v3/upload_data.py way: one module, no Rojo).

    python tools/studio/lobby_v5/upload_build.py --group 11116787 BuildArenaGate
Studio (Edit): require(InsertService:LoadAsset(<id>):FindFirstChild("Build", true))()
"""
import argparse
import json
import os
import sys
from xml.sax.saxutils import escape

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "opencloud"))
import upload_models as U  # noqa: E402

EXPORTS = os.path.join(ROOT, "art-source", "lobby", "Exports")
ap = argparse.ArgumentParser()
ap.add_argument("--group", required=True)
ap.add_argument("name")
a = ap.parse_args()
src = "return function()\n" + open(os.path.join(HERE, a.name + ".luau"), encoding="utf-8").read() + "\nend\n"
out = os.path.join(EXPORTS, "Build_V5.rbxmx")
with open(out, "w", encoding="utf-8", newline="\n") as f:
    f.write(
        '<roblox version="4"><Item class="Folder" referent="RBX0"><Properties><string name="Name">V5Build</string></Properties>'
        '<Item class="ModuleScript" referent="RBX1"><Properties><string name="Name">Build</string>'
        f'<ProtectedString name="Source">{escape(src)}</ProtectedString></Properties></Item></Item></roblox>'
    )
rec_path = os.path.join(EXPORTS, "assets.json")
rec = json.load(open(rec_path)) if os.path.exists(rec_path) else {}
have = rec.get("V5_Build")
meta = (
    {"assetId": str(have["assetId"])}
    if have
    else {"assetType": "Model", "displayName": "GG_Lobby_V5_Build", "description": "GlitchedGauntletGame lobby V5 build script", "creationContext": {"creator": {"groupId": a.group}}}
)
body, ctype = U.multipart({"request": json.dumps(meta)}, "fileContent", out, "model/x-rbxm")
op = U.request("PATCH" if have else "POST", f"{U.API}/assets" + (f"/{have['assetId']}" if have else ""), body, ctype)
resp = U.poll(op["path"]) if "path" in op and not op.get("done") else op.get("response", op)
rec["V5_Build"] = {"assetId": int(resp.get("assetId") or resp.get("path", "").split("/")[-1])}
with open(rec_path, "w") as f:
    json.dump(rec, f, indent=1, sort_keys=True)
os.remove(out)
print(rec["V5_Build"]["assetId"])
