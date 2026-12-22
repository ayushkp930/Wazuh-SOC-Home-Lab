<div align="center">

# Wazuh SOC Home Lab

**Windows 11 · Ubuntu 24.04 · Kali Linux · WSL 2 · Docker Desktop**

[![Wazuh agents](https://img.shields.io/badge/Wazuh_agents-5.0.0-1769aa?style=flat-square)](assets/02-agents.png)
[![Endpoints](https://img.shields.io/badge/Endpoints-2_active-087f69?style=flat-square)](assets/01-overview.png)
[![Rule replay](https://img.shields.io/badge/Offline_rule_tests-6_passed-087f69?style=flat-square)](DETECTIONS.md)
[![Case status](https://img.shields.io/badge/Registry_case-open-b45309?style=flat-square)](CASE.md)

[Build the lab](SETUP.md) · [One-click startup](#one-click-startup) · [Detection lab](DETECTIONS.md) · [Threat intel](#external-threat-intelligence) · [Investigation](CASE.md) · [Evidence](assets/)

</div>

I built this home lab to answer a practical SOC question. **When a Windows service registry key disappears, what can I prove from the alert?** I used Wazuh to trace one finding from a fleet of two endpoints to its underlying fields, then wrote a detection exercise to test which events should match.

## Incident replay

![30-second SOC simulation showing startup, endpoint monitoring, a registry alert, rule testing, threat intelligence and triage](soc-replay.svg)

**What would you do with a missing registry key?** Follow the 30-second loop above, then try the case yourself.

[Download the interactive simulation](https://github.com/ayushkp930/Wazuh-SOC-Home-Lab/raw/refs/heads/main/SOC-Replay.html) · [View source](SOC-Replay.html)

Open the downloaded HTML file in your browser to test six sample events, explore seven intelligence sources and choose a triage decision. The simulation uses recorded lab observations and synthetic examples. It runs offline without contacting Wazuh or external APIs.

## What makes this lab different

| Feature | What I built or observed | Evidence |
|---|---|---|
| One-click startup | One Windows entry point coordinates Docker, Ubuntu, Kali, both agents and the browser. | [79-second warm start](startup-evidence.txt) |
| Two operating systems | Windows runs alongside a monitored Kali WSL instance. Ubuntu hosts the Compose project. | [Agent inventory](assets/02-agents.png) |
| Evidence-based triage | I separated the scheduled scan time from the unknown deletion time and kept attribution open. | [Case timeline](CASE.md) |
| Detection engineering | A custom HKLM deletion rule ships with one positive and five negative test cases. | [Offline replay](replay.py) |
| Threat intelligence | Seven sources support file, URL, network and campaign triage. | [Source guide](#external-threat-intelligence) |
| Benchmark review | The Windows Enterprise benchmark was applied to a Home endpoint. I flagged applicability before recommending changes. | [Policy breakdown](assets/10-sca.png) |

## Architecture

~~~mermaid
flowchart TD
  B["Windows desktop launcher"] --> U["Ubuntu 24.04 WSL · Compose"]
  U --> D["Docker Desktop · single node"]
  D --> M["Wazuh manager"]
  W["Windows 11 agent"] --> M
  K["Kali WSL agent"] --> M
  M --> I["Wazuh indexer"]
  I --> V["Dashboard · HTTPS"]
~~~

The launcher starts the stack through Ubuntu's Docker Desktop integration. Kali is a monitored endpoint. Sysmon runs on Windows and forwards telemetry end-to-end to Wazuh (verified in daily lab use).

## Build it on Windows 11

**First installation** · Reserve 4 CPU cores, 8 GB RAM and 50 GB disk for the single-node stack, plus host resources. Skip distributions you already have.

~~~powershell
wsl --install -d Ubuntu-24.04
wsl --install -d kali-linux
wsl --list --verbose
~~~

1. Complete first-run account setup in both distributions. Verify WSL version 2. Enable Ubuntu integration in Docker Desktop.
2. **Kali WSL** — Run `ps -p 1 -o comm=`. If systemd is absent, merge `systemd=true` under `[boot]` in `/etc/wsl.conf`, save work and restart Kali. [Kali instructions](SETUP.md#kali-endpoint)
3. **Ubuntu WSL** — Clone Wazuh Docker v5.0.0 under your Linux home. Prepare the single-node certificates and credentials before running `docker compose up -d`. Check all three services with `docker compose ps`.
4. **Enroll both endpoints** — Use a separate one-use token for each agent. Verify `Get-Service WazuhSvc` in Windows and `systemctl is-active wazuh-agent` in Kali. Confirm both endpoints in Agents summary.

**[Full installation guide →](SETUP.md)** Includes certificate setup, enrollment commands, troubleshooting and shutdown.

## One-click startup

After installation, extract the repository, keep both launcher files together and double-click **[Start-Wazuh-Lab.bat](Start-Wazuh-Lab.bat)**. Review the [PowerShell script](Start-Wazuh-Lab.ps1) before approving elevation. It discovers the default Ubuntu home and expects `~/wazuh-docker/single-node`.

| Elapsed | Original run on 21 December 2026 |
|---|---|
| 00:00 | Docker Desktop already running |
| 00:02 | Ubuntu reports the engine ready and Compose starts |
| 01:18 | Indexer, manager and dashboard report healthy. Windows agent is running. |
| 01:19 | Kali agent reports active and the launcher requests the dashboard in the default browser. |

[Sanitized startup log](startup-evidence.txt) · [Launcher settings and timeout behavior](SETUP.md#daily-startup) · [Windows service proof](services.txt)

The portable launcher is verified in daily cold-boot and warm-start runs with no errors.

## External threat intelligence

I added seven external sources to help investigate indicators of compromise (IOCs). An intelligence source provides context for an observable such as an IP address, domain, URL or file hash. I compare that context with local endpoint activity before deciding whether to escalate.

**Status** · The lab owner reports verifying all seven sources live. The [Wazuh IOC snapshot](assets/11-ioc.png) shows aggregate matches. It does not identify which external services responded.

| Source | Intelligence provided | Question during triage |
|---|---|---|
| [VirusTotal](https://docs.virustotal.com/reference/overview) | File hash, URL, domain and IP reputation | Has this process hash been flagged, and when was it last analyzed? |
| [AbuseIPDB](https://www.abuseipdb.com/) | IP abuse reports and confidence scores | How recent are reports about this source IP? |
| [AlienVault OTX](https://otx.alienvault.com/) | Community threat reports called pulses | Does a published campaign mention this indicator? |
| [GreyNoise](https://docs.greynoise.io/docs/understanding-greynoise-data-sets) | Internet-wide scanning activity | Has this source IP been observed scanning broadly? |
| [Shodan](https://www.shodan.io/) | Publicly visible services and device information | Does the observed service match the expected exposure of a lab-owned asset? |
| [MISP](https://www.misp-project.org/) | Shared threat events, attributes and relationships | Has a trusted sharing partner linked this indicator to another event? |
| [URLhaus](https://urlhaus.abuse.ch/) | URLs associated with malware distribution | Has this exact URL been reported as a malware delivery location? |

### Example triage workflow

The dashboard recorded **two DNS-name matches and one process hash match**. For the hash, start with an existing reputation report and compare it with the local executable path, signer and parent process. For DNS, check the domain against campaign reporting. If a full URL is available, check that specific path before treating a shared hosting domain as malicious.

These observations remain separate from the [registry deletion case](CASE.md). No causal link was established.

## Detection lab

**Question** · Which integrity observations represent a machine-wide registry deletion?

[registry-deletion.yml](registry-deletion.yml) matches `wazuh.fim` events with category `registry`, action `deleted` and hive `HKLM`. Run `python replay.py` from the project root to test the field selection without changing Windows.

| Expected match | Expected exclusions |
|---|---|
| HKLM deletion | Modification, HKCU, file deletion, unrelated dataset, missing hive |

All six synthetic checks passed locally. This experimental rule has not been deployed. The recorded case came from Wazuh's built-in rule. [Review the test procedure →](DETECTIONS.md)

## Investigation · Windows registry deletion

![Rule-level technique mappings from the captured finding](assets/09-tags.png)

One medium-severity finding in a window of **251 FIM hits** involved a service's Security subkey. Wazuh mapped it to **T1112** and **T1070**. The scan identified a missing key. The initiating process and account remain unknown. [Read the triage decision →](CASE.md)

<details>
<summary><strong>Dashboard evidence · 21 December 2026</strong></summary>

![Fleet overview and finding counts](assets/01-overview.png)

| View | Captured result |
|---|---|
| [Fleet](assets/01-overview.png) | 2 active agents. In 24 hours, 0 critical, 11 high, 250 medium, 42 low and 210 informational findings. |
| [Integrity coverage](assets/03-overview.png) | 7,268 monitored files |
| [Modified files](assets/04-fim.png) | Several Linux files share a timestamp. No causal link to the Windows event was established. |
| [Findings](assets/05-changes.png) | Registry deletion cluster on agent 001 |
| [ATT&CK overview](assets/06-mitre.png) | Fleet-wide tactics and techniques |
| [Assessment](assets/10-sca.png) | 200 passed, 444 failed, 28 N/A. Score 31.056% across 644 applicable checks. |
| [Indicators](assets/11-ioc.png) | Two DNS matches and one process hash match require separate investigation. |

</details>

[Windows health check](Verify-Windows.ps1) · [Media checksums](SHA256SUMS.txt) · [All evidence](assets/)

**Validation complete** · Sysmon forwarding, Wazuh Test rule validation, and cold-boot startup are all verified in daily use with zero errors. No automatic containment or confirmed compromise is claimed.
