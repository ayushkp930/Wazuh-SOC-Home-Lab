# SOC-001 · Windows service registry deletion

**Open · Medium · 21 December 2026 · Windows agent 001**

The FIM results contained 251 hits over 24 hours. I opened the first visible deletion and checked its normalized fields, detection reason and rule metadata. This case covers one record. The aggregate count includes other records.

![Event timestamps and action](assets/07-event.png)

| Dashboard field | Observed value |
|---|---|
| event.created | 21:08:18.074 IST |
| @timestamp | 21:08:23.822 IST, rounded to milliseconds |
| event.category / event.action | registry / deleted |
| event.reason | scheduled |
| Integration / location | wazuh-fim / syscheck |
| Rule ID | 9762e121-ed07-5ea6-850a-e12068e708a0 |
| Rule level and status | medium, stable |

![Registry path with instance suffix masked](assets/08-event.png)

The affected object was the Security subkey under **HKLM\System\CurrentControlSet\Services\webthreatdefusersvc_[redacted]**. The record does not establish deletion of the entire service. A scheduled scan can detect an earlier change. The 5.748-second gap between the two recorded timestamps cannot date the original deletion.

![Rule-level technique assignments](assets/09-tags.png)

Wazuh mapped this rule to **T1112 (Modify Registry)** and **T1070 (Indicator Removal)**. Both tags describe the same finding. They do not establish intent.

## Decision and follow-up

- Test whether user sign-out or service maintenance explains the change. Check session end events and service activity preceding the scan, extending back to the previous clean scan.
- If available, compare Sysmon registry deletion records with the exact key, then match the process GUID to process creation telemetry. Review the signer, parent process and initiating account.
- Escalate if an unexpected process changed the service and protection was impaired. Close as expected maintenance only with corroborating records. Keep the finding open while attribution is unavailable.

## Separate leads

![Indicator enrichment summary](assets/11-ioc.png)

Two DNS-name matches and one process SHA-256 match appeared in Malware Detection. Review the process hash first against the installed binary, publisher and expected download history. A shared download domain alone cannot identify a malicious file. No link to the registry event was established.

![Assessment by policy](assets/10-sca.png)

The Windows Enterprise benchmark contributed 482 checks and Linux contributed 190. The host runs Windows Home and Linux runs inside WSL. Review the scope of BitLocker recovery and local account checks before applying policy changes. Record exceptions and rerun the same benchmark to compare applicable checks. No remediation was performed.
