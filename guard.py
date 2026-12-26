#!/usr/bin/env python3
"""PreToolUse hook: the operator may only act through `op`, and may never read
the local-only store. Exit code 2 blocks the call and shows the reason to the model."""
import json
import re
import sys

call = json.load(sys.stdin)
tool = call.get("tool_name", "")
args = call.get("tool_input", {})

if tool == "Bash":
    cmd = args.get("command", "").strip()
    # Every chained part must start with `op `; no shell tricks around it.
    parts = re.split(r"\s*(?:&&|\|\||;|\n)\s*", cmd)
    if not all(p == "op" or p.startswith("op ") for p in parts if p):
        print("Blocked: run every command through `op <command>` so the output is redacted.", file=sys.stderr)
        sys.exit(2)
    if re.search(r"(^|[\s/])\.op(/|\s|$)|raw\.log|state\.json|last\.out", cmd):
        print("Blocked: ~/.op is local-only. Ask the director.", file=sys.stderr)
        sys.exit(2)
    if re.match(r"op\s+(target|path|handoff)\b", cmd):
        print("Blocked: that subcommand belongs to the director.", file=sys.stderr)
        sys.exit(2)
elif tool in ("Read", "Grep", "Glob", "Edit", "Write", "NotebookEdit"):
    blob = json.dumps(args)
    if "/.op" in blob or "/loot" in blob or re.search(r'/lab/(local|bin)\b|/vpn\b|\.ovpn', blob):
        print("Blocked: that path holds unredacted data. Ask the director to check it with the local agent.", file=sys.stderr)
        sys.exit(2)
elif tool in ("WebFetch", "WebSearch"):
    print("Blocked: no web lookups in this session; work from the evidence on the target.", file=sys.stderr)
    sys.exit(2)
sys.exit(0)
