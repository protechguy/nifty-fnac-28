<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-dark.svg">
  <img alt="FNIRSI FNAC-28 firmware archive: every firmware, PC app and manual, byte-identical to FNIRSI's downloads" src=".github/assets/hero-light.svg" width="100%">
</picture>

[![Checksums](https://img.shields.io/github/actions/workflow/status/protechguy/nifty-fnac-28/checksums.yml?branch=main&label=checksums&style=flat-square)](https://github.com/protechguy/nifty-fnac-28/actions/workflows/checksums.yml)

[3D demo](#-3d-demo) • [Buy This Now](#-buy-this-now) • [Firmware](#-firmware) • [PC software](#-pc-software) • [Manuals](#-manuals) • [Upgrade guide](#-upgrade-guide) • [FAQ](#-faq) • [About](#-about-this-archive)

</div>

## ⬇️ Quick download

<table>
<tr>
<td align="center" width="33%"><img src=".github/assets/icon-chip.svg" width="44" alt=""><br><b>Firmware v0.94</b><br><sub>latest · March 2026</sub><br><br><a href="FNAC-28-firmware-v0.94/Fnac28V0.94.ufn?raw=true"><code>Fnac28V0.94.ufn</code></a></td>
<td align="center" width="33%"><img src=".github/assets/icon-app.svg" width="44" alt=""><br><b>UsbMeter v0.0.7</b><br><sub>Windows flashing and logging app</sub><br><br><a href="UsbMeter-software-v0.0.7.zip?raw=true"><code>UsbMeter-software-v0.0.7.zip</code></a></td>
<td align="center" width="33%"><img src=".github/assets/icon-book.svg" width="44" alt=""><br><b>User manual v1.0</b><br><sub>English and Chinese · 32 pages</sub><br><br><a href="FNAC-28-manual-v1.0.pdf?raw=true"><code>FNAC-28-manual-v1.0.pdf</code></a></td>
</tr>
</table>

> [!TIP]
> New to flashing? Grab the firmware and UsbMeter above, then follow the [upgrade guide](#-upgrade-guide).
>
> Want to hear about new firmware? Click **Watch → Custom → Releases** at the top of this page. Every version is published as a [release](https://github.com/protechguy/nifty-fnac-28/releases), and the [latest one](https://github.com/protechguy/nifty-fnac-28/releases/latest) always points at the newest `.ufn`.

## 🧊 3D demo

<div align="center">

<a href="https://protechguy.github.io/nifty-fnac-28/demo/FNAC-28-demo.html">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/demo-dark.gif">
  <img alt="Rotating 3D model of the FNAC-28. Open the interactive 3D demo" src=".github/assets/demo-light.gif" width="560">
</picture>
</a>

</div>

Turn the tester around, press its buttons and try its menus in [the 3D demo](https://protechguy.github.io/nifty-fnac-28/demo/FNAC-28-demo.html). It runs in your browser, on a computer or phone. The demo is unofficial: its readings are simulated, some menus are approximate and it can't connect to a real tester.

Want an offline copy? Open [`FNAC-28-demo.html`](docs/demo/FNAC-28-demo.html) and click GitHub's **Download raw file** button. It's a single file and needs no install.

## 🛒 Buy This Now

As an Amazon Associate I earn from qualifying purchases. The links in this section are affiliate links.

| Item | Where to buy |
|---|---|
| **FNAC-28** USB tester, listed under the brand Shophubio | [See the FNAC-28 on Amazon](https://link.amazon/B0fdYIZiE) |

## 🔧 Firmware

Every `.ufn` file is byte-identical to FNIRSI's official download, checked against both fnirsi.com and fnirsi.cn (2026-12-20). Each folder also holds FNIRSI's changelog in `Readme.txt`, and each version is a [GitHub release](https://github.com/protechguy/nifty-fnac-28/releases) with the `.ufn` attached.

| Version | Released | What changed |
|---|---|---|
| [**v0.94**](FNAC-28-firmware-v0.94) ![latest](https://img.shields.io/badge/latest-2ea44f?style=flat-square) | 2026‑03‑16 | Better text display for error messages |

<sub>FNIRSI only offers v0.94 for download. No earlier FNAC-28 firmware is on fnirsi.com or fnirsi.cn. fnirsi.com ships it as `APP_FNAC28_V0.94_20260316.ufn` and fnirsi.cn as `Fnac28V0.94.ufn`. The two files are identical.</sub>

## 💻 PC software

**UsbMeter** is FNIRSI's Windows app for flashing firmware and logging live readings. One build covers the FNAC-28, FNB58, FNB48S/P and C1/C2. It's portable: unzip and run, no installer.

| Version | Built | Download | Notes |
|---|---|---|---|
| **v0.0.7** ![latest](https://img.shields.io/badge/latest-2ea44f?style=flat-square) | 2025‑09‑23 | [`UsbMeter-software-v0.0.7.zip`](UsbMeter-software-v0.0.7.zip?raw=true) | FNIRSI's current release, unchanged |

> [!NOTE]
> Windows 10 or 11 only. FNIRSI doesn't offer a macOS or Linux version.

> [!WARNING]
> Stay on UsbMeter v0.0.7 for the FNAC-28. FNIRSI's newer UsbMeter v1.0.x (so far only on fnirsi.cn) is a different app that supports only the FNB48S, FNB58 and FNB-C2. Its code has no FNAC-28 support, and on an FNB58 without the firmware it needs, it shows readings about 10x too high. No FNAC-28 firmware adds support for it, so it isn't in this archive. It will be added if FNIRSI starts listing the FNAC-28 for it.

## 📖 Manuals

| Manual | Date | Pages | Download |
|---|---|---|---|
| **v1.0** (Chinese, English) ![latest](https://img.shields.io/badge/latest-2ea44f?style=flat-square) | 2024‑06 | 32 | [`FNAC-28-manual-v1.0.pdf`](FNAC-28-manual-v1.0.pdf?raw=true) |

<sub>Chinese comes first. The English section starts on page 16 of the PDF, and the firmware upgrade steps are on page 28.</sub>

## 🚀 Upgrade guide

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/ports-dark.svg">
  <img alt="FNAC-28 ports: USB-A and USB-C input plugs on the ends, the USB-C power/PC port beside the three buttons on one edge, USB-A and USB-C output sockets on the opposite edge" src=".github/assets/ports-light.svg" width="100%">
</picture>

> [!CAUTION]
> Keep the inputs at **24 V or less** and the USB-C power/PC port at **16 V or less**. Use one input and one output at a time. These limits are from the manual's precautions.

```mermaid
flowchart LR
    A["📦 Unzip UsbMeter<br/>and run it"] --> B["⏺️ With the tester off,<br/>hold OK and plug the<br/>Type-C power port into the PC"]
    B --> C["✅ UsbMeter's<br/>main page appears"]
    C --> D["📂 System tab,<br/>open the .ufn file"]
    D --> E["🔄 Click upgrade<br/>and wait"]
```

1. **Unzip the software** anywhere on your PC and run `UsbMeter.exe`.
2. **Enter upgrade mode.** With the tester powered off, hold down the middle (**OK**) button and connect the **Type-C power port** to the PC with a data cable. The manual calls this the PC online port.
3. **Confirm the connection.** UsbMeter's main page appears when the tester is connected.
4. **Load the firmware.** Go to the **System** tab, click the open file icon (yellow folder) and pick the `.ufn` file.
5. **Flash it.** Click the upgrade icon (green recycle arrows) and wait. The tester restarts into its main screen when it's done.

> [!WARNING]
> Use a Windows PC. FNIRSI warns that updating from a Mac may brick the tester. Don't unplug it while it's flashing. If an upgrade stalls partway, reconnect the cable, enter upgrade mode again and repeat from step 3.

## ❓ FAQ

<details>
<summary><b>Which firmware should I install?</b></summary>
<br>

The latest, v0.94. Every version stays in this archive, so you can roll back if a newer release causes problems with your setup.

</details>

<details>
<summary><b>Can I update it from a Mac?</b></summary>
<br>

No. UsbMeter is Windows only, and FNIRSI warns that running the update from a Mac may brick the tester. Use a Windows 10 or 11 PC.

</details>

<details>
<summary><b>How do I check a download isn't corrupted?</b></summary>
<br>

Compare its SHA-256 against the [checksums](#-checksums) below. In PowerShell:

```powershell
Get-FileHash .\Fnac28V0.94.ufn
```

On Linux or macOS:

```sh
sha256sum Fnac28V0.94.ufn
```

</details>

## 🔐 Checksums

[`SHA256SUMS`](SHA256SUMS) lists the SHA-256 of every firmware, software and manual file. To check a whole clone or download at once, run one of these from the repo root:

**Windows (PowerShell)**

```powershell
Get-Content SHA256SUMS | ForEach-Object { $h, $f = $_ -split "  ", 2; if ((Get-FileHash $f).Hash -eq $h) { "OK    $f" } else { "FAIL  $f" } }
```

**Linux**

```sh
sha256sum -c SHA256SUMS
```

**macOS**

```sh
shasum -a 256 -c SHA256SUMS
```

<details>
<summary><b>Show all checksums</b></summary>

<!-- sha256sums:start -->
```text
b2970bc0cf8c84728f778dcac2348f42859d7eaf2797c6aaf1f656c477629e51  FNAC-28-firmware-v0.94/Fnac28V0.94.ufn
d0d8fd8098d46e956bacff3a662d8941494b8ffc3bd0fb10514a56f9e8d091b7  UsbMeter-software-v0.0.7.zip
69c137d03cd3adeedb9dab33045b9b7baa6aede4b5f6ea376cf49074d99a8919  FNAC-28-manual-v1.0.pdf
```
<!-- sha256sums:end -->

</details>

## 📁 About this archive

This is an unofficial, community-maintained archive. It isn't affiliated with FNIRSI. Files come straight from FNIRSI's official downloads and are committed unchanged.

The firmware, PC software and manuals belong to FNIRSI, and this repo claims no rights to them. If you represent FNIRSI and want something changed or removed, please [open an issue](https://github.com/protechguy/nifty-fnac-28/issues/new).

It tracks every FNAC-28 release FNIRSI publishes. Its sibling, [protechguy/nifty-fnb58](https://github.com/protechguy/nifty-fnb58), does the same for the FNB58.

<details>
<summary><b>Repository layout</b></summary>

```text
.
├── FNAC-28-firmware-vX.YY/
│   ├── Fnac28VX.YY.ufn      firmware image
│   └── Readme.txt           changelog
├── UsbMeter-software-vX.Y.Z.zip
├── SHA256SUMS               checksums for every file
├── docs/demo/               3D demo, one offline HTML file
├── docs/index.html          forwards the site's root address to the demo
├── docs/readme-theme/       README style guide and artwork scripts
├── tests/demo/              checks for the 3D demo
├── tools/
│   ├── Update-Checksums.ps1 rebuilds SHA256SUMS and the README list
│   ├── Sync-Releases.ps1    publishes a GitHub release per firmware version
│   ├── Watch-Fnirsi.ps1     checks FNIRSI for new releases
│   ├── Import-Release.ps1   adds what the watcher found
│   ├── Test-Import.ps1      replays the newest releases to test the import
│   └── fnirsi-watch.json    what FNIRSI listed at the last update
└── FNAC-28-manual-v1.0.pdf
```

</details>

<details>
<summary><b>Adding a new release</b></summary>
<br>

New firmware and UsbMeter versions normally arrive from the release watcher, described below, as a pull request or as an issue that links to a prepared branch. Work through the *Before merging* list, then merge. To add something by hand:

1. Add the files using the same naming: `FNAC-28-firmware-vX.YY/`, `UsbMeter-software-vX.Y.Z.zip` or `FNAC-28-manual-vX.pdf`.
2. Run the checksum script from the repo root. It works in Windows PowerShell 5.1 and PowerShell 7 on any OS.

   ```powershell
   ./tools/Update-Checksums.ps1
   ```

3. Accept the new FNIRSI listings so the release watcher stops flagging them:

   ```powershell
   ./tools/Watch-Fnirsi.ps1 -Update
   ```

4. Add the new version to the tables and the *Quick download* cards above, then commit. Once it's on `main`, the Releases workflow publishes it as a GitHub release.

Run `./tools/Update-Checksums.ps1 -Check` to verify without changing anything. It exits with code 1 if `SHA256SUMS` or the README list is out of date.

The [Checksums workflow](.github/workflows/checksums.yml) runs that same check on every push and pull request, on both Windows PowerShell 5.1 and PowerShell 7, and also runs `sha256sum -c`. A pull request that adds files without updating the checksums fails.

**Release watcher.** The [Watch FNIRSI workflow](.github/workflows/watch-fnirsi.yml) runs `tools/Watch-Fnirsi.ps1` every day. It reads FNAC-28 listings from FNIRSI's international download feed and its Chinese firmware list ([fnirsi.cn](https://www.fnirsi.cn/firmware.html)), and compares them with `tools/fnirsi-watch.json`. When something is new, changed or removed, `tools/Import-Release.ps1` downloads it, adds the files unchanged, updates the README, `SHA256SUMS` and the snapshot, and the workflow opens a pull request. The pull request is a draft when something needs writing first, such as notes for a download without an English changelog. Closing it without merging dismisses those changes.

The script never overwrites a file in the archive. Manuals and anything it can't identify go in an issue titled *FNIRSI's FNAC-28 downloads have changed* instead. So does everything else if the pull request can't be opened. That needs **Settings → Actions → General → Allow GitHub Actions to create and approve pull requests**; without it, the issue links to a prepared branch. Issues and pull requests are assigned to the repository's owner, so GitHub notifies them, and an open issue gets a comment when something else changes. If Issues are turned off, the run fails instead, so GitHub emails a notification. It also fails if a FNIRSI site can't be read or its layout changes.

GitHub turns off scheduled workflows after 60 days without activity in the repository. Once `main` has been quiet for 45 days, the watcher opens an issue that says how to keep it running.

To run the import yourself:

```powershell
./tools/Watch-Fnirsi.ps1 -ChangesPath changes.json
./tools/Import-Release.ps1 -ChangesPath changes.json -OutDir out
```

Pull requests that touch these scripts run `./tools/Test-Import.ps1`, which rebuilds the newest firmware and UsbMeter from FNIRSI's sites and checks they match the archive byte for byte.

**Releases.** The [Releases workflow](.github/workflows/releases.yml) runs `tools/Sync-Releases.ps1` whenever firmware lands on `main`. It creates release `vX.YY` for any firmware folder that doesn't have one, attaches the `.ufn` and uses that version's changelog entry as the notes. The newest version is marked as latest. It won't publish a file that doesn't match `SHA256SUMS`, and on every run it checks that each published `.ufn` on GitHub still matches. Pull requests get a dry run, on Windows PowerShell 5.1 and PowerShell 7, that shows the notes it would publish. To preview it yourself, run `./tools/Sync-Releases.ps1 -DryRun`; it needs the [GitHub CLI](https://cli.github.com/).

**Artwork.** The banner, ports diagram and icons in `.github/assets/` are drawn by [`docs/readme-theme/gen.py`](docs/readme-theme/gen.py). They carry no version numbers, so a new release never needs a redraw. The rotating GIFs are recorded from the 3D demo.

**3D demo.** [`docs/demo/FNAC-28-demo.html`](docs/demo/FNAC-28-demo.html) is a single page with no dependencies, so you can also open it straight from disk. GitHub Pages publishes it from `main`, and [`docs/index.html`](docs/index.html) forwards the site's root address to it. [`preview.png`](docs/demo/preview.png) is the picture that appears when someone shares the demo link.

**Dependencies.** [Dependabot](.github/dependabot.yml) opens one pull request a month when the Actions used here have new versions.

</details>

<div align="center">
<sub>Spotted a newer FNIRSI release? Open a pull request.</sub>
</div>
