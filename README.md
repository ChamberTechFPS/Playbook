# ChamberTech Playbook

ChamberTech Playbook is an [AME Wizard](https://ameliorated.io) playbook I built to set up a fresh Windows 11 install for competitive gaming. You load it, pick your options, and it does the rest in one pass.

Watch the install walkthrough: [ChamberTech Playbook install tutorial](https://youtu.be/jzM9MHyzCiI)

## 1.4 beta

This branch uses the numeric AME version 1.4.0. The release link below
points to published builds. Test this branch on a spare installation.

Open [Match Ready](PostInstall/MatchReady.html) offline or press M in the
post-install menu. Export preferences before closing. Loading a file fills
in the checklist only. All practice confirmations reset on a profile change.
Use N for a 20-probe check of the local IPv4 gateway. Unanswered ICMP
probes alone cannot establish game packet loss.

Run Verify with option 1 and compare the JSON reports from
%ProgramData%\ChamberPostInstall\logs. Reports include device names.
Review them before sharing. For automation, Verify-Chamber.ps1 -StrictExit
returns 0 for no reported failures or warnings with a receipt and manifest,
1 for failures or script errors, 2 for missing elevation and 3 for warnings
or missing deployment data. A clean report cannot certify anti-cheat access.
Confirm by joining a practice server.

Preview restore with option 5. Missing boot and TCP data use Windows
fallbacks, including a 30-second boot timeout. A missing saved plan uses
Balanced. Reinstall removed apps manually. Back up NVIDIA profiles separately.

Run tests/Test-Playbook.ps1 in Windows PowerShell 5.1 for offline checks.
Before shipping, exercise both install paths and restore on a fresh Windows
VM, including offline and missing-installer cases. Test hardware on real PCs.

## What it does

- Sets a power plan based on your hardware, and tunes boot settings and background services.
- Applies registry tweaks for latency and input.
- Blocks telemetry and removes the consumer apps you don't need. The Store, winget and Windows Security stay.
- Cleans up the UI: dark mode, classic right-click menu, file extensions on.
- Leaves Secure Boot, TPM 2.0 and VBS on, so Vanguard, FACEIT, Easy Anti-Cheat and BattlEye can run. Turning VBS and Memory Integrity off is optional, and that choice warns that Valorant and FACEIT may refuse to start.
- Opens a Driver Setup page after install so you know what to install and in what order.

## Install

1. Download the latest `Chamber.apbx` from [Releases](https://github.com/ChamberTechFPS/Playbook/releases).
2. Download and open AME Wizard from [ameliorated.io](https://ameliorated.io).
3. Drag `Chamber.apbx` into AME Wizard and follow the prompts.
4. Restart when it's done and follow the Driver Setup page.

Before you start:

- Windows 11 24H2, 25H2 or 26H2, x64 only. I recommend a fresh install.
- Install all Windows updates first.
- You need an internet connection.

ISO injection is supported too. Here's the guide: [ISO injection guide](https://youtu.be/uGvz4M7Lj4Q)

## Check it worked

Run `C:\ChamberTech\PostInstall\START-HERE.bat` as administrator. It checks the tweaks against your actual system and can build a report to send me if something looks off.

## Read it yourself

Everything in ChamberTech Playbook is plain-text YAML and PowerShell. An `.apbx` is a renamed 7z archive (password `malte`, which is an AME convention, not a secret), so you can open it and read every file. Releases are built by GitHub Actions straight from this repo, and each one ships with `SHA256SUMS.txt`.

## Use at your own risk

ChamberTech Playbook makes big changes to Windows. Use it at your own risk.

## Help and links

- Discord: [discord.gg/TG4djSaZ2w](https://discord.gg/TG4djSaZ2w)
- Want it done for you? I tune PCs by hand: [chambertech.net](https://chambertech.net)
- X: [＠chambertech_](https://x.com/ChamberTech_)
- YouTube: [youtube.com/@ChamberTech](https://youtube.com/@ChamberTech)

## License

[CC BY-NC-SA 4.0](LICENSE). Commercial redistribution needs permission from ChamberTech LLC.
