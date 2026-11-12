#!/usr/bin/env python3
"""合并 i18n_fragments/*.json 到 HarmonyOS 字符串资源（base=中文，en_US=英文）。

用法：python scripts/merge-i18n.py
- i18n_fragments/<name>.json 格式：{"key": {"zh": "...", "en": "..."}, ...}
- 追加到 entry/src/main/resources/base/element/string.json（zh）
- 生成 entry/src/main/resources/en_US/element/string.json（en，含已有条目的英文翻译）
- 交叉校验：扫描 .ets 里引用的 app.string.<key> 必须都存在；未被引用的 key 给出警告
"""

import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FRAG_DIR = os.path.join(ROOT, "i18n_fragments")
BASE_JSON = os.path.join(ROOT, "entry", "src", "main", "resources", "base", "element", "string.json")
EN_DIR = os.path.join(ROOT, "entry", "src", "main", "resources", "en_US", "element")
ETS_DIR = os.path.join(ROOT, "entry", "src", "main", "ets")

# base 里已有条目的英文翻译（key → en）
EXISTING_EN = {
    "module_desc": "PlanetX — a 3-minute galactic personality test to unlock your career potential",
    "EntryAbility_desc": "Take the galactic personality test and explore your career personality and direction.",
    "EntryAbility_label": "PlanetX",
    "internet_reason": "Accesses PlanetX cloud services to sync personality test and job-seeking data",
    "dlp_hide_status_reason": (
        "Detects anti-peep status on sensitive pages such as resumes, candidates, and salaries; "
        "automatically applies a privacy shield to the window when someone else is looking"
    ),
    "privacy_policy_url": "https://genz.ltd/legal/privacy.html",
    "terms_of_service_url": "https://genz.ltd/legal/terms.html",
}


def main() -> int:
    # 1. 读 fragments
    merged: dict = {}
    frag_files = sorted(f for f in os.listdir(FRAG_DIR) if f.endswith(".json"))
    for fname in frag_files:
        with open(os.path.join(FRAG_DIR, fname), encoding="utf-8-sig") as fh:
            data = json.load(fh)
        for key, val in data.items():
            if key in merged:
                print(f"FAIL 重复 key {key}（{fname}）")
                return 1
            if "zh" not in val or "en" not in val:
                print(f"FAIL {fname} 的 {key} 缺 zh/en")
                return 1
            merged[key] = {"zh": val["zh"], "en": val["en"]}
    print(f"fragments: {len(frag_files)} 个文件，{len(merged)} 个 key")

    # 2. 读 base（中文），追加缺失 key
    with open(BASE_JSON, encoding="utf-8") as fh:
        base = json.load(fh)
    existing_names = {item["name"] for item in base["string"]}
    for key in sorted(merged):
        if key in existing_names:
            continue
        base["string"].append({"name": key, "value": merged[key]["zh"]})
    with open(BASE_JSON, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(base, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    print(f"base string.json: {len(base['string'])} 条")

    # 3. 生成 en_US
    os.makedirs(EN_DIR, exist_ok=True)
    en_items = []
    for item in base["string"]:
        name = item["name"]
        if name in merged:
            en = merged[name]["en"]
        elif name in EXISTING_EN:
            en = EXISTING_EN[name]
        else:
            print(f"FAIL 已有条目 {name} 没有英文翻译")
            return 1
        en_items.append({"name": name, "value": en})
    en_path = os.path.join(EN_DIR, "string.json")
    with open(en_path, "w", encoding="utf-8", newline="\n") as fh:
        json.dump({"string": en_items}, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    print(f"en_US string.json: {len(en_items)} 条")

    # 4. 交叉校验：.ets 引用的 key 必须存在
    known = {item["name"] for item in base["string"]}
    referenced: set = set()
    pattern = re.compile(r"app\.string\.([A-Za-z0-9_]+)")
    for dirpath, _dirs, files in os.walk(ETS_DIR):
        for f in files:
            if not f.endswith(".ets"):
                continue
            path = os.path.join(dirpath, f)
            with open(path, encoding="utf-8") as fh:
                text = fh.read()
            for m in pattern.finditer(text):
                referenced.add(m.group(1))
    missing = sorted(referenced - known)
    if missing:
        for k in missing:
            print(f"FAIL 代码引用了不存在的资源 key: {k}")
        return 1
    unused = sorted(known - referenced - set(EXISTING_EN))
    if unused:
        print("WARN 未被引用的 key（可能是默认值经 Res.get 使用或多余）:")
        for k in unused:
            print(f"  - {k}")
    print(f"引用校验通过：{len(referenced)} 个被引用 key 均存在")
    return 0


if __name__ == "__main__":
    sys.exit(main())
