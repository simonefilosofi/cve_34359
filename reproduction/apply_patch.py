#!/usr/bin/env python3
"""
CVE-2024-34359 - CONTROLLED remediation.

Instead of installing a different released version, this script takes the
*installed vulnerable* llama-cpp-python and applies ONLY the upstream one-line
security fix (PR #1441) to its `llama_chat_format.py`, leaving everything else
byte-for-byte identical. This isolates the single variable responsible for the
fix: any behavioural difference between the vulnerable and the patched-in-place
container is attributable to this change alone.

The upstream fix swaps the unrestricted `jinja2.Environment` for Jinja2's
`ImmutableSandboxedEnvironment`, whose attribute-access hooks forbid the dunder
walk (`__init__`, `__globals__`, ...) that the SSTI chain depends on.
"""
import importlib.util
import re
import sys

spec = importlib.util.find_spec("llama_cpp.llama_chat_format")
if spec is None or not spec.origin:
    print("[x] llama_cpp.llama_chat_format not found - is llama-cpp-python installed?")
    sys.exit(2)

path = spec.origin
src = open(path, encoding="utf-8").read()

# 1) Ensure the sandbox class is imported (right after `import jinja2`).
import_line = "from jinja2.sandbox import ImmutableSandboxedEnvironment"
if import_line not in src:
    src, n = re.subn(r"(^import jinja2$)",
                     r"\1\n" + import_line, src, count=1, flags=re.MULTILINE)
    if n != 1:
        print("[x] could not locate `import jinja2` to add the sandbox import.")
        sys.exit(3)

# 2) Replace every unrestricted engine with the sandboxed one.
src, n = re.subn(r"jinja2\.Environment\(", "ImmutableSandboxedEnvironment(", src)
if n == 0:
    print("[x] no `jinja2.Environment(` occurrences found - nothing patched.")
    sys.exit(4)

open(path, "w", encoding="utf-8").write(src)
print(f"[+] Applied CVE-2024-34359 fix in place: {path}")
print(f"[+] Replaced {n} unrestricted Jinja2 environment(s) with "
      "ImmutableSandboxedEnvironment.")
