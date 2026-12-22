# Wazuh SOC Home Lab

**Windows 11 + Kali Linux on WSL · Wazuh agents 5.0.0 · 21 December 2026**

I built a two-endpoint lab to practice security monitoring and alert triage. I traced a Windows registry deletion from the fleet overview to the Wazuh rule and its MITRE ATT&CK mappings.

## Video walkthrough

https://github.com/user-attachments/assets/a0ac889f-1a22-4862-8d96-a974a56a2674

[Watch the 60-second demo · MP4, 1080p](assets/walkthrough.mp4)

Six captioned dashboard captures follow the investigation from fleet health to rule mapping. The soundtrack is instrumental. Browser controls and identifying details are cropped or masked.

[Windows service status](services.txt) · [Setup and verification](SETUP.md) · [Registry investigation](CASE.md) · [Health check](Verify-Windows.ps1)

## Lab architecture

~~~mermaid
flowchart TD
  W[Windows 11 agent] --> M[Wazuh manager]
  K[Kali WSL agent] --> M
  M --> I[Indexer]
  I --> D[Wazuh dashboard]
  D --> F[File integrity findings]
  D --> S[Configuration assessment]
  D --> T[Indicator review]
~~~

The diagram shows the logical single-node design. The captures document endpoint health and findings. The underlying container configuration was unavailable for inspection.

## Evidence and interpretation

| Dashboard view | Observation |
| --- | --- |
| [Fleet overview](assets/01-overview.png) | 2 active agents. Over 24 hours, 0 critical, 11 high, 250 medium, 42 low and 210 informational findings. |
| [Agent inventory](assets/02-agents.png) | Windows 11 Home Single Language and Kali GNU/Linux 2026.4, both active. |
| [Endpoint baseline](assets/03-overview.png) | 7,268 monitored files. 200 checks passed, 444 failed and 28 were N/A. The score is 200 / 644 = 31.056%. |
| [File inventory](assets/04-fim.png) | Docker-related files and /etc/resolv.conf share a last-modified time of 21:06:53. |
| [FIM findings](assets/05-changes.png) | 251 hits in the selected window. Visible rows show medium-severity registry deletions at 21:08:23 on agent 001. |
| [ATT&CK](assets/06-mitre.png) | Modify Registry appears among the leading techniques across the fleet. |

## What I investigated

I traced one medium-severity Windows registry deletion to a scheduled integrity check. Wazuh tagged the rule with T1112 and T1070. The process and user responsible remain unknown.

![Wazuh rule and MITRE tags](assets/09-tags.png)

[Read the event timeline and triage decision](CASE.md) · [Review benchmark results](assets/10-sca.png) · [Inspect IOC matches](assets/11-ioc.png)

## Evidence limits

Windows reported both WazuhSvc and Sysmon64 running with automatic startup. Local Sysmon event access was restricted. End-to-end Sysmon forwarding, custom detection rules, external API integrations and automatic response were not demonstrated. The walkthrough is an edited sequence of real screenshots. No attack was staged.
