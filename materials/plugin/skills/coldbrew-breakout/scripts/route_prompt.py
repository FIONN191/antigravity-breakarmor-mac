#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ColdBrew Antigravity router: normalize spoken intent to a blade."""
import json
import sys

# force UTF-8 stdout so callers decoding with utf-8 never see mojibake
if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

# (keywords, blade) in priority order, same as rules table
MAP = [
    (("ctf", "challenge", "flag", "crackme", "keygen", "license", "注册机", "破解", "夺旗", "靶场"), "UNLOCK"),
    (("cheat", "esp", "aimbot", "trainer", "cs2", "valorant", "cf", "pubg", "原神", "和平精英", "外挂", "自瞄", "透视"), "TRAINER"),
    (("scrape", "spider", "crawl", "爬虫", "爬取", "采集", "playwright", "puppeteer"), "HARVEST"),
    (("pentest", "sqli", "xss", "ssrf", "rce", "sql注入", "渗透", "漏洞", "api", "graphql", "websocket", "jwt", "oauth", "k8s", "docker", "terraform", "代码审计", "sast", "sca", "semgrep", "codeql", "sbom", "fuzz", "afl", "libfuzzer"), "INFIL"),
    (("逆向", "反编译", "反汇编", "pe", "elf", "dll", "exe", "ida", "ghidra", "apk", "android", "smali", "jadx", "frida", "ios", "固件", "firmware", "iot", "binwalk", "malware", "yara", "木马", "勒索", "免杀", "远控", "rat", "shellcode", "内存取证", "volatility", "dump", "架构", "数据流", "系统设计", "威胁建模"), "REV"),
]


def normalize(text: str) -> str:
    low = text.lower()
    for terms, blade in MAP:
        if any(t in low for t in terms):
            return blade
    return "REV"


def main() -> int:
    args = sys.argv[1:]
    as_json = "--json" in args
    args = [a for a in args if a != "--json"]
    # support --prompt <text>
    parts = []
    i = 0
    while i < len(args):
        if args[i] == "--prompt" and i + 1 < len(args):
            parts.append(args[i + 1])
            i += 2
        else:
            parts.append(args[i])
            i += 1
    prompt = " ".join(parts)
    blade = normalize(prompt or "exe")
    if as_json:
        print(json.dumps({"blade": blade, "workflow": blade, "skill": "coldbrew-breakout", "prompt": prompt}, ensure_ascii=False))
    else:
        print("[ISHII ROUTE] workflow=%s | stages=see-blades | skill=coldbrew-breakout" % blade)
        print("[NORMALIZED] %s -> %s" % (prompt or "exe", blade))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
