# Deployment and verification

This guide reconstructs the lab layout. The dashboard confirmed both agents and the Windows service check ran locally. Docker and WSL were inaccessible from the verification shell, so the following deployment steps are a reproduction guide. Exact Compose settings and container versions remain unverified.

## 1. Prepare the host

Use Windows 11 with virtualization enabled, WSL 2, a Kali distribution and a Docker engine reachable from the chosen Linux shell. From PowerShell, check the distribution and WSL version with `wsl --list --verbose`. In Kali, run the following before installing the stack.

~~~sh
docker version
docker compose version
docker context show
free -h
df -h .
~~~

Confirm both the client and server respond. If only the client responds, check the engine and selected context. Avoid running two competing copies of the stack.

## 2. Start the central components

Follow the [Wazuh single-node Docker guide](https://documentation.wazuh.com/current/deployment-options/docker/wazuh-container.html). Choose a release compatible with the agents, review its resource requirements and use the matching Compose files. Generate certificates per that release and keep credentials outside version control. For an existing installation, reuse its certificates and volumes.

From its single-node directory, validate the project and start only a prepared deployment.

~~~sh
docker compose config --services
docker compose up -d
docker compose ps
~~~

Check manager, indexer and dashboard health. Open the dashboard using the configured HTTPS address and trusted certificate. The captured lab used localhost. Inspect service logs locally if an indexer fails to start. Remove secrets before sharing excerpts.

## 3. Enroll the endpoints

Open **Agents summary → Deploy new agent**. Select the endpoint platform and architecture. Use a manager address reachable from that endpoint and a distinct agent name. Use the installation instructions and enrollment credentials generated for that deployment. Repeat for Kali from its Linux shell. See [enrollment requirements](https://documentation.wazuh.com/current/user-manual/agent/agent-enrollment/requirements.html). Existing active agents need no repeat enrollment.

- Windows — run [Verify-Windows.ps1](Verify-Windows.ps1) from PowerShell. Review the service status and recent Sysmon event metadata.
- Kali — run `systemctl is-active wazuh-agent` if systemd is enabled. Otherwise inspect the agent through the service manager installed in that distribution.
- Dashboard — confirm each endpoint appears once, with the intended OS and an active connection. Agent health alone cannot prove log coverage.

## 4. Validate collection

1. Check the Windows agent configuration for the Microsoft-Windows-Sysmon/Operational channel. Compare a recent local record with Threat Hunting using host, time, provider and event ID. Forwarding remains unverified in this capture.
2. Under File Integrity Monitoring, check Inventory first. In Findings, open a row and compare event.created, @timestamp, event.reason and the rule. Use the [case study](CASE.md) for a worked example.
3. In Configuration Assessment, compare each policy with the endpoint edition. Record passed, failed and excluded checks separately.
4. In Malware Detection, distinguish DNS matches from process hashes. Verify the underlying process and provenance before assigning an incident status.

## 5. Troubleshoot

| Symptom | First check |
| --- | --- |
| Docker Desktop pipe unavailable | Check the engine used by the actual WSL project before assuming the manager is offline. |
| Agent disconnected | Compare the configured manager address, enrollment state and clock with a working endpoint. |
| Missing results | Clear stale filters and check the time zone, scope and last scan time. |
| Sysmon access denied | Record the evidence gap and have an authorized analyst inspect the channel. |
| SCA score differs | Compare policy versions and exclude N/A checks from the denominator. |
