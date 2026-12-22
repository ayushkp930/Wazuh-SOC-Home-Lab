# Detection engineering | HKLM registry deletion

**Experimental · Wazuh 5 · offline selection tests only**

[Rule YAML](registry-deletion.yml) · [Replay](replay.py) · [Original finding](CASE.md)

## Why this rule exists

A scheduled scan found a missing Security subkey beneath a Windows service. The original finding came from the built-in Wazuh FIM rule. The lab rule is a separate exercise in selecting machine-wide registry deletions. It deliberately covers the entire HKLM hive so an analyst can measure the noise before narrowing the scope.

| Field | Required value | Purpose |
|---|---|---|
| event.dataset | wazuh.fim | Select integrity observations |
| event.category | registry | Exclude file events |
| event.action | deleted | Exclude updates |
| registry.hive | HKLM | Restrict the selection to machine-wide keys |

All four fields must match. A scheduled observation gives a detection time. The actual change may be earlier. A technique label alone cannot establish persistence.

## Local test

From the repository root, run `python replay.py` on Windows or `python3 replay.py` in Linux. The script reads the JSON-formatted selection inside the YAML file and compares synthetic scalar fields. Expect one match and five exclusions. It does not parse the full Wazuh schema, start a detector or modify registry keys.

## Validate on an isolated Wazuh 5 lab

1. In **Ruleset management**, select **Draft**. Create a custom integration titled `lab-registry` in the system-activity category. Leave the protected FIM integration unchanged.
2. In **Rules → Create rule → YAML Editor**, select that integration and paste [registry-deletion.yml](registry-deletion.yml). The product must match the integration title. Resolve any version-specific validation errors before proceeding.
3. Promote the draft to **Test**. In **Log test**, use a sanitized copy of an existing raw FIM event. Check the normalized output for all four fields. A custom integration does not automatically inherit the protected integration's decoder. If routing or normalization differs, stop and reconcile the mappings before activation.
4. For indexed validation, use a dedicated test detector with the system-activity source `wazuh-events-v5-system-activity`. Confirm the input records carry those fields and the rule is selectable. A findings index contains already evaluated results and can double-count activity.
5. Compare a known deletion, modification and file event. Save the detector name, timestamps and matched rule ID. Avoid enabling a second detector against production data until duplicates and false positives have been reviewed. Disable the test detector when finished.

## Analyst decision

Prioritize security-related service subkeys. Compare logoff, software servicing and process telemetry over the scan interval. Record the exact key and process identity before suppressing a recurrent benign pattern. Never suppress the entire hive based on a single example.

[Wazuh detection workflow](https://documentation.wazuh.com/current/user-manual/data-analysis/detection-workflow.html) · [Detector configuration](https://documentation.wazuh.com/current/user-manual/data-analysis/detectors.html) · [MITRE T1112](https://attack.mitre.org/techniques/T1112/)
