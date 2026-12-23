# Builds Localizable.xcstrings and InfoPlist.xcstrings from the keys the compiler extracted.
import json, glob, sys, os
sys.path.insert(0, os.path.dirname(__file__))
from translations import T, INFO
dd, out_dir = sys.argv[1], sys.argv[2]
keys = set()
for f in glob.glob(dd + "/Build/Intermediates.noindex/Menu3D.build/*/Menu3D.build/Objects-normal/arm64/*.stringsdata"):
    for items in json.load(open(f))["tables"].values():
        keys.update(i["key"] for i in items)
missing = sorted(k for k in keys if k not in T)
unused = sorted(k for k in T if k not in keys)
def unit(v): return {"stringUnit": {"state": "translated", "value": v}}
strings = {}
for k in sorted(keys | set(T)):
    if k not in T: continue
    pt, es = T[k]
    strings[k] = {"localizations": {"pt-BR": unit(pt), "es": unit(es)}}
    if k != k.replace("%@, %@", ""):
        pass
cat = {"sourceLanguage": "en", "strings": strings, "version": "1.0"}
json.dump(cat, open(out_dir + "/Localizable.xcstrings", "w"), ensure_ascii=False, indent=2, sort_keys=True)
info = {"sourceLanguage": "en", "version": "1.0", "strings": {k: {"localizations": {"en": unit(en), "pt-BR": unit(pt), "es": unit(es)}} for k, (en, pt, es) in INFO.items()}}
json.dump(info, open(out_dir + "/InfoPlist.xcstrings", "w"), ensure_ascii=False, indent=2, sort_keys=True)
print("keys", len(keys), "missing", missing, "unused", unused)
