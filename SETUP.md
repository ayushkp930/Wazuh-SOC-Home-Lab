# Build the lab | Windows 11, Ubuntu and Kali

[Home](README.md) · [Startup evidence](startup-evidence.txt) · [Detection lab](DETECTIONS.md)

**Choose your starting point.** If the stack is installed and both agents are enrolled, skip to [Daily startup](#daily-startup). The build steps below reconstruct a fresh Wazuh 5.0.0 lab. The original launcher log establishes the startup sequence. A clean install has not been replayed here.

## 1. Prepare Windows and WSL 2

Budget at least 4 CPU cores, 8 GB RAM and 50 GB storage for the single-node stack. Leave room for Windows, Docker Desktop and Kali. Enable hardware virtualization and install Docker Desktop with its Linux WSL 2 backend. Keep the stack local to a trusted lab network.

Run in elevated Windows PowerShell. Skip already installed distributions. Restart when prompted and complete each distribution's first-run Linux account setup.

~~~powershell
wsl --install -d Ubuntu-24.04
wsl --install -d kali-linux
wsl --update
wsl --list --verbose
~~~

Both distributions should show version 2. If an existing distro reports 1, back it up first, then use `wsl --set-version kali-linux 2` or the corresponding Ubuntu name. Match the launcher variables to the registered names.

### Kali endpoint

Open `wsl -d kali-linux`. Run `ps -p 1 -o comm=`. If it does not return `systemd`, merge the following into `/etc/wsl.conf` with `sudoedit /etc/wsl.conf`, preserving other sections.

~~~ini
[boot]
systemd=true
~~~

Save work in Kali, exit, run `wsl --terminate kali-linux` in Windows and reopen Kali. Verify PID 1 again. Run `sudo apt update`. The agent will be installed in step 4.

### Ubuntu Docker host

In Docker Desktop enable **Settings → Resources → WSL Integration → Ubuntu-24.04**. Apply changes, then open `wsl -d Ubuntu-24.04`. This layout uses Docker Desktop's engine. Avoid installing another daemon inside Kali for this stack.

~~~bash
sudo apt update
sudo apt install -y git curl ca-certificates
docker version
docker compose version
docker info
sysctl vm.max_map_count
~~~

Confirm Docker reports both client and server. The indexer needs vm.max_map_count of at least 262144 on the engine host. If lower, follow the Docker host guidance below and recheck after restarting the engine. Changing only an unrelated distro may leave the engine unchanged.

## 2. Prepare a fresh single-node deployment

In the Ubuntu user's Linux home directory, separate from this portfolio repository, run the following **once**.

~~~bash
cd ~
git clone --branch v5.0.0 --depth 1 https://github.com/wazuh/wazuh-docker.git
cd ~/wazuh-docker/single-node
curl -fsS -o wazuh-certs-tool.sh https://packages.wazuh.com/production/5.x/installation-assistant/wazuh-certs-tool-5.0.0.sh
~~~

Review the downloaded tool and the pinned release instructions. On a fresh deployment create `config.yml` in this folder using the single-node identities below. Preserve any existing configuration and CA on a running installation.

~~~yaml
nodes:
  indexer:
    - name: wazuh.indexer
      dns: "wazuh.indexer"
  manager:
    - name: wazuh.manager
      dns: "wazuh.manager"
  dashboard:
    - name: wazuh.dashboard
      dns: "wazuh.dashboard"
~~~

Choose a stable Docker host address reachable from Windows and Kali on TCP 1517. Test from both clients after startup. A localhost dashboard on Windows does not guarantee that Kali can use the same address. Use the agent-facing IP for the certificate and enrollment token.

~~~bash
read -rp "Docker host IP reachable by both agents: " LAB_IP
test -n "$LAB_IP" && sudo bash ../tools/utils/deployment/certificates-conf.sh --cert --copy --priv --agent-san "$LAB_IP"
~~~

Back up `wazuh-ca/` privately. Never commit the CA key, credentials, registration tokens, agent keys or raw service logs. Keep the release's credential files under `config/credentials/` private. If required files are missing, check the release instructions before starting Compose.

## 3. Start and verify services

~~~bash
cd ~/wazuh-docker/single-node
docker compose config --services
docker compose up -d
docker compose ps
docker compose logs --tail 40 wazuh.dashboard
~~~

Wait for indexer, manager and dashboard health checks. Resolve certificate or mount errors before enrollment. Open the configured HTTPS dashboard on TCP 443. The original launcher opens `https://localhost`. For certificate validation use a matching DNS name and the verified lab CA. The admin credential is in `config/credentials/indexer.env`. Do not paste it into screenshots or this repository.

## 4. Enroll two endpoints

In Ubuntu, generate a separate short-lived, one-use token for each new endpoint. Use the same LAB_IP from certificate generation. If the shell changed, set LAB_IP again first.

~~~bash
cd ~/wazuh-docker/single-node
docker compose exec wazuh.manager /var/wazuh-manager/bin/wazuh-manager-authd --create-enrollment-token --address "${LAB_IP:?Set the agent-facing IP first}" --max-uses 1 --ttl 1h
~~~

**Windows 11** — In **Agents summary → Deploy new agent**, choose the Windows package matching the host architecture. Install the signed agent with the generated enrollment instructions and a unique name. Use its enrollment interface for the Windows token. Start WazuhSvc if necessary. Run `Get-Service WazuhSvc,Sysmon64` and check the Windows row in the dashboard.

**Kali WSL** — Download the matching Wazuh 5 DEB using the [Linux agent guide](https://documentation.wazuh.com/current/installation-guide/wazuh-agent/wazuh-agent-package-linux.html). Verify its architecture with `dpkg --print-architecture`. From a directory with just that verified agent package, run in Bash with a fresh token.

~~~bash
sudo -v
read -rsp "Kali enrollment token: " TOKEN
echo
sudo WAZUH_ENROLLMENT_TOKEN="$TOKEN" WAZUH_AGENT_NAME="Kali-WSL" dpkg -i ./wazuh-agent_*.deb
unset TOKEN
sudo systemctl daemon-reload
sudo systemctl enable --now wazuh-agent
systemctl is-active wazuh-agent
~~~

Verify two distinct active rows in [Agents summary](assets/02-agents.png). A running service alone cannot confirm enrollment. Reuse the existing identity when restarting an enrolled agent.

## Daily startup

1. Download the repository from **Code → Download ZIP** and extract it. Keep [Start-Wazuh-Lab.bat](Start-Wazuh-Lab.bat) and [Start-Wazuh-Lab.ps1](Start-Wazuh-Lab.ps1) together in a trusted folder. Review both before granting elevation. Only launch a Compose project you control.
2. The shared script resolves the default Ubuntu user's home and expects `~/wazuh-docker/single-node`. Inspect `$UbuntuDistro`, `$KaliDistro`, `$UbuntuProject`, `$Containers` and `$DashboardUrl` for local differences. The CHANGE_ME value triggers automatic discovery. Compare expected names with `docker compose ps`.
3. Double-click the BAT and approve the Windows elevation prompt if you trust the files. Docker Desktop starts if needed. The script checks Docker readiness, runs Compose, polls container health, checks the Windows service, starts the Kali agent and opens the default browser.
4. Review `Wazuh-Startup.log` alongside the scripts. Docker and container polling each allow 60 attempts five seconds apart. A container timeout still opens the dashboard for diagnosis. A missing Windows service or inactive Kali agent can produce a warning. Verify both agent rows before calling startup successful.

The published copy removes the personal home path and the execution-policy override. Follow local script signing policy if PowerShell blocks it. [Original run](startup-evidence.txt) documents a warm start on 21 December. The portable variant passed syntax checks only.

## Verification and shutdown

Run [Verify-Windows.ps1](Verify-Windows.ps1). If Sysmon is installed, compare a local provider, host, timestamp and event ID with Threat Hunting. The original check lacked permission to read the Sysmon channel. Use [CASE.md](CASE.md) for a verified FIM example and [DETECTIONS.md](DETECTIONS.md) for the offline exercise.

To pause central services without removing volumes, run `docker compose stop` in the Ubuntu single-node directory. Agents may remain running. Avoid deleting volumes when troubleshooting.

| Symptom | First check |
|---|---|
| No Docker server | Confirm Docker Desktop is running and Ubuntu integration is enabled. Test docker info inside Ubuntu. |
| Kali service manager unavailable | Verify PID 1 and restart Kali after saving wsl.conf. |
| Dashboard unavailable | Inspect dashboard health and logs, TCP 443 conflicts and certificate names. |
| Enrollment rejected | Verify agent-facing address, TCP 1517, certificate SAN, token lifetime and remaining uses. |
| FIM shows no events | Check the monitored scope, most recent scan and dashboard time range. |
| Unexpected score | Compare benchmark edition and remove N/A checks from the denominator. |

## Reference documentation

[WSL installation](https://learn.microsoft.com/en-us/windows/wsl/install) · [systemd on WSL](https://learn.microsoft.com/en-us/windows/wsl/systemd) · [Docker Desktop WSL](https://docs.docker.com/desktop/features/wsl/) · [Wazuh Docker deployment](https://documentation.wazuh.com/current/deployment-options/docker/wazuh-container.html) · [Wazuh enrollment](https://documentation.wazuh.com/current/user-manual/agent/agent-enrollment/requirements.html)

These links track current documentation. Check the release number before applying instructions to a pinned lab.
