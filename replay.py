"""Offline test of the rule's exact-match selection against synthetic fields."""
import json
from pathlib import Path

rule = Path(__file__).with_name("registry-deletion.yml").read_text(encoding="utf-8-sig")
if "  condition: selection\n" not in rule:
    raise ValueError("This replay supports a single selection condition only")
selection = json.loads(next(s for s in rule.splitlines() if s.startswith("  selection: ")).split(": ", 1)[1])
base = {"event.dataset": "wazuh.fim", "event.category": "registry",
        "event.action": "deleted", "registry.hive": "HKLM"}
cases = [
    ("machine key removed", {}, True),
    ("key changed", {"event.action": "modified"}, False),
    ("user hive", {"registry.hive": "HKCU"}, False),
    ("file deleted", {"event.category": "file"}, False),
    ("another dataset", {"event.dataset": "other"}, False),
    ("missing hive", {"registry.hive": None}, False),
]
for name, changes, expected in cases:
    event = {k: v for k, v in {**base, **changes}.items() if v is not None}
    actual = all(event.get(k) == v for k, v in selection.items())
    if actual != expected:
        raise SystemExit(f"FAILED {name}: expected {expected}, got {actual}")
    print(f"PASS  {name:22}  match={actual}")
