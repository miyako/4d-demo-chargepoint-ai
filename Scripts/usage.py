#!/usr/bin/env python3
"""Sum tokens and working time from a Claude Code session transcript: usage.py <session.jsonl>

A streamed reply is logged several times with the same message ID; the last record holds its final usage.
Working time adds the gaps between consecutive records, leaving out waits before a message from the user and any gap over
ten minutes, the longest a single command may run here: a longer gap means the session was idle."""
import json, sys
from datetime import datetime
use, last, busy, first = {}, None, 0.0, None
for line in open(sys.argv[1]):
    r = json.loads(line)
    if r.get("timestamp"):
        t = datetime.fromisoformat(r["timestamp"].replace("Z", "+00:00"))
        c = (r.get("message") or {}).get("content")
        typed = r.get("type") == "user" and not r.get("isMeta") and not (isinstance(c, list) and any(x.get("type") == "tool_result" for x in c if isinstance(x, dict)))
        if last and t > last and not typed and (t - last).total_seconds() <= 600:
            busy += (t - last).total_seconds()
        first = first or t
        last = max(last or t, t)
    m = r.get("message") or {}
    if r.get("type") == "assistant" and m.get("usage"):
        use[m["id"]] = m["usage"]
k = ["input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens", "output_tokens"]
total = [sum(u.get(x) or 0 for u in use.values()) for x in k]
for x, n in zip(k, total): print(f"{x:30}{n:>14,}")
print(f"{'total':30}{sum(total):>14,}\nreplies {len(use)}, working {busy/60:.0f} min, from {first:%F %H:%M} to {last:%F %H:%M} UTC")
