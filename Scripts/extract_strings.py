#!/usr/bin/env python3
"""Lists the localizable string keys used in Swift sources (SwiftUI LocalizedStringKey
contexts, String(localized:), LocalizedStringResource…), with interpolations converted to
format specifiers the way Xcode does. Used by build_string_catalogs.py."""
import re
import sys
from pathlib import Path

CALLS = r"(?:Text|Label|Button|Section|Picker|Toggle|TextField|LabeledContent|navigationTitle|ContentUnavailableView|DatePicker|Link|confirmationDialog|configurationDisplayName|description|LocalizedStringKey|IntentDescription|String\(localized:|QuarterHourPicker\(title:|title:|detail:|LocalizedStringResource =)"
PATTERN = re.compile(CALLS + r"\s*\(?\s*\"((?:[^\"\\]|\\.)*)\"")
# Bare string literals returned for LocalizedStringKey results (e.g. `case .working: "At work"`).
CASE_PATTERN = re.compile(r"case \.[a-zA-Z]+: \"((?:[^\"\\]|\\.)*)\"")

INT_HINTS = ("count", "remaining", "working", "Limit", "rank", "hours", "minutes")


def to_key(literal: str) -> str:
    def repl(m):
        expr = m.group(1)
        return "%lld" if any(h in expr for h in INT_HINTS) else "%@"
    out, i = "", 0
    # Replace \( ... ) with balanced parentheses.
    while i < len(literal):
        if literal.startswith("\\(", i):
            depth, j = 1, i + 2
            while j < len(literal) and depth:
                depth += {"(": 1, ")": -1}.get(literal[j], 0)
                j += 1
            out += repl(re.match(r"(.*)", literal[i + 2:j - 1]))
            i = j
        else:
            out += literal[i]
            i += 1
    return out.replace('\\"', '"')


def keys_in(paths):
    keys = set()
    for path in paths:
        for f in Path(path).rglob("*.swift"):
            src = f.read_text(encoding="utf-8")
            for m in PATTERN.finditer(src):
                if "verbatim" in src[max(0, m.start() - 12):m.start() + 12]:
                    continue
                keys.add(to_key(m.group(1)))
            if "LocalizedStringKey" in src:
                for m in CASE_PATTERN.finditer(src):
                    keys.add(to_key(m.group(1)))
    return keys


if __name__ == "__main__":
    for k in sorted(keys_in(sys.argv[1:])):
        print(repr(k))
