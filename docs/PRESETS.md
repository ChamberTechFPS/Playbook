# Presets and options

[← Back to the README](../README.md)

The first page in AME Wizard asks you to pick a preset. Both are free, both are supported, and neither is the "better" one. Pick the one that matches how you use the PC.

## The two presets

| | Competitive | Daily Driver |
| --- | --- | --- |
| **Who it's for** | A PC that is mostly for games | A PC you also work, study or live on |
| **Power** | ChamberTech power plan: Ultimate Performance on desktops, Balanced-based on laptops and dual-CCD Ryzen X3D. Hibernation off | Windows keeps its own power plan, sleep and hibernation |
| **Look** | Dark mode, left-aligned taskbar, no search box or Task View button, classic right-click menu, no lock screen, File Explorer opens to This PC with file extensions and hidden files shown | Windows keeps the look you have |
| **Animations and transparency** | Off | Left as they are |
| **Everyday apps** | Removed: Outlook, Teams, Phone Link, OneDrive, Sticky Notes, Clock, Quick Assist, To Do, Media Player, Sound Recorder | Kept |
| **Shutdown** | Shorter wait for apps and services to close | Windows defaults |
| **Memory** | Kernel code kept in RAM on PCs with 8 GB or more | Windows default |

Competitive is exactly what version 1.x applied. If you are upgrading and want the same result, pick Competitive.

### What both presets do

- Game Mode on, low-latency presentation for borderless DX10/11 games, mouse acceleration off, Fault Tolerant Heap off.
- Telemetry services, telemetry scheduled tasks, ads, tips, suggested apps, web results in Start, Copilot and Recall off.
- Promotional and casual apps removed: Solitaire, Clipchamp, the Copilot app, Widgets, Bing and MSN apps, Feedback Hub, Get Help, Power Automate, Whiteboard, Maps, the Office hub, Spotify, Dev Home, LinkedIn, Skype, Cortana and Mixed Reality Portal.
- Widgets, Chat and Copilot buttons off the taskbar. Game audio no longer drops during calls. *End task* on the taskbar right-click menu.
- Windows stays on its current yearly release. Monthly security updates keep installing.

### What neither preset touches

Secure Boot, TPM, Microsoft Defender, Windows Update, the Microsoft Store, winget, Windows Search, and Xbox and Game Pass (unless you tick *Remove Xbox apps and services*).

### Switching presets later

Daily Driver works by leaving things alone, so it does not undo what Competitive already applied. To switch from Competitive to Daily Driver, open **Start > ChamberTech > ChamberTech Tools**, pick **Undo**, then run the playbook again and choose Daily Driver. Going from Daily Driver to Competitive needs no undo: just run it again.

## Windows Update options

Both are off unless you tick them.

**Pause Windows Updates.** Pauses Windows Update until 2038 using Windows' own pause, so Settings > Windows Update shows a **Resume** button. Store and Xbox downloads still work. The cost is real: you get no security fixes while paused. I use it on a PC during a tournament week, not as a permanent setting.

**Stop Windows Update installing drivers.** Windows Update can replace a GPU driver you installed with an older one. This stops that. It also stops chipset, Wi-Fi and network drivers arriving from Windows Update, so you install those yourself. On a USB install, Wi-Fi may not work until you do.

## Security options

Both are off unless you tick them. If you are not sure, leave them off. You can change either one later without re-running the playbook.

**Turn off VBS and Memory Integrity.** Virtualization-based security isolates part of Windows from the rest. It costs some performance in CPU-limited games, and how much depends on your CPU. I won't quote a number I haven't measured on your PC. Before you tick it:

- It breaks WSL2, Windows Sandbox and Docker Desktop.
- Some anti-cheat checks for it. As I read the publishers' pages on 2026-11-10: [Battlefield 6](https://www.ea.com/games/battlefield/battlefield-6/news/get-ready-for-battlefield-6) needs the PC to be capable of VBS and Memory Integrity, FACEIT is rolling out a VBS requirement, and [Riot](https://support-valorant.riotgames.com/) can require Memory Integrity on accounts it has restricted. Games change these rules. The publisher's page wins over this one.
- To turn it back on: Windows Security > Device security > Core isolation > Memory integrity, then restart.

**Turn off Smart App Control.** Smart App Control blocks apps Microsoft's cloud does not recognise, which can include game installers, mod tools and overclocking utilities. Turning it off removes one layer of protection against unknown apps. Since the April 2026 update Windows lets you turn it back on from Windows Security > App & browser control without reinstalling.

## What is never an option

- **Turning off Defender.** Tamper Protection makes Windows ignore it on a fresh install, and telling people to disable antivirus is what malware does.
- **Turning off Secure Boot or TPM.** Vanguard, Battlefield 6 and Call of Duty require them.
- **Deleting Windows Update or the Store.** Game Pass, Gaming Services and security fixes all depend on them.
