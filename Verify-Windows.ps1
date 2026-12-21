Get-Service -Name WazuhSvc,Sysmon64 | Select-Object Name,Status,StartType
try {
  Get-WinEvent -LogName 'Microsoft-Windows-Sysmon/Operational' -MaxEvents 5 -ErrorAction Stop |
    Select-Object TimeCreated,Id,ProviderName
} catch {
  Write-Warning 'Sysmon records unavailable. Check channel availability and read permissions.'
}
