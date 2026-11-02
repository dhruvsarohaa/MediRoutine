import json
import re
import sys

swift_path, dart_path = sys.argv[1], sys.argv[2]
src = open(swift_path, encoding="utf-8").read()
body = src[src.index("private let translations"):]
assert '\\"' not in body, "escaped quotes present; parser below assumes none"

out = [
    "// GENERATED from MediRoutine/Services/LanguageManager.swift:57-303 (exact copy of the Swift tables).",
    "// Regenerate instead of editing by hand. Missing keys fall back to Hindi, then to the English key.",
    "",
    "import '../../models/app_language.dart';",
    "",
    "const Map<AppLanguage, Map<String, String>> kTranslations = {",
]
counts = {}
for m in re.finditer(r"\.(\w+): \[(.*?)\n        \]", body, re.S):
    lang, block = m.group(1), m.group(2)
    pairs = re.findall(r'"([^"]*)": "([^"]*)"', block)
    counts[lang] = len(pairs)
    out.append(f"  AppLanguage.{lang}: {{")
    for k, v in pairs:
        out.append(f"    {json.dumps(k, ensure_ascii=False)}: {json.dumps(v, ensure_ascii=False)},".replace("$", "\\$"))
    out.append("  },")
out.append("};")
open(dart_path, "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")

swift_pairs = len(re.findall(r'^\s+"[^"]*": "[^"]*",?\s*$', body, re.M))
print(counts, "languages:", len(counts))
print("swift pairs:", swift_pairs, "generated:", sum(counts.values()))
