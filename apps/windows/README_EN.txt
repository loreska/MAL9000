MAL 9000 - WINDOWS LAUNCHER

1. Extract the whole ZIP folder, keeping SearchCore.cs, lang and assets together.
2. Connect your PC to the monitor's Wi-Fi / LAN and power on MAL 9000.
3. Double-click Launch_MAL9000.cmd for English or Avvia_MAL9000.cmd for Italian.
   Choose the monitor network, then click SEARCH NETWORK.
4. Select the result and click OPEN DASHBOARD. COPY ADDRESS lets you open it
   on a phone connected to the same network.

The launcher uses Windows PowerShell 5.1, normally included with Windows 10/11,
and Windows .NET libraries. Automated checks passed on Windows PowerShell 5.1
and PowerShell 7. It needs no Wi-Fi password or Telegram token and stores no
device/IP history. Each search runs when requested.

If Windows blocks a downloaded script, close the launcher, open the ZIP's
Properties and select Unblock, if available, before extracting again.
The starter applies RemoteSigned to its own process only, leaving permanent
settings unchanged. Managed PCs may block scripts under company policy.
In that case use the serial monitor or router's device list to obtain the IP.

The launcher checks /stato on HTTP port 80 and identifies this project's JSON.
Supported firmware includes 5.7, 5.8 and MAL 9000 5.8.1.
It searches private IPv4 networks only: 192.168.x.x, 10.x.x.x and 172.16-31.x.x.
For networks up to /24 it checks the current subnet, at most 254 addresses.
On larger networks it checks only the PC's local /24 segment and says so in
the window. It does not provide mDNS or assign a fixed address.

If nothing is found, check the selected network, device power, VPN and guest
network isolation. Retry after a few seconds. For larger or separated networks,
get the IP from the router or serial monitor. No firmware update is needed
to use the launcher.

Create a desktop shortcut to Launch_MAL9000.cmd if desired. Set the shortcut's
icon to assets/MAL9000.ico through its Properties.

Developer checks, with no network scan:
  powershell -NoProfile -File Trova_MAL9000.ps1 -SelfTest -Language en
Demo mode, with no scan or real dashboard opening:
  powershell -NoProfile -STA -File Trova_MAL9000.ps1 -Demo -Language en

C# helper compilation, subnet generation, JSON recognition and demo rendering
were checked in both languages. Discovery of a physical ESP32 on the user's
network still needs testing.
