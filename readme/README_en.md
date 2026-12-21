<div align="center">

<h1>Zaneon</h1>

> **Zaneon is a fork of [Bettbox](https://github.com/appshubcc/Bettbox) (GPL-3.0)**, itself based on [FlClash](https://github.com/chen08209/FlClash) and powered by the [Mihomo](https://github.com/MetaCubeX/mihomo) core. All credit for the underlying work goes to the upstream projects; see [Acknowledgments](#acknowledgments).

<p><strong>Another Better Network Toolbox</strong> — A lightweight, high-performance cross-platform Mihomo routing &amp; DNS debugging client</p>

<p>
  <a href="https://github.com/ZaneZhanghz/Zaneon/releases/latest"><img src="https://img.shields.io/github/v/release/ZaneZhanghz/Zaneon?style=flat-square&label=Release&labelColor=1f2328&color=238636" alt="Latest Release" /></a>
  <a href="https://github.com/MetaCubeX/mihomo/releases/latest"><img src="https://img.shields.io/github/v/release/MetaCubeX/mihomo?style=flat-square&label=Mihomo&labelColor=1f2328&color=6e40c9" alt="Mihomo Core" /></a>
</p>

<p>
  <a href="#features">Features</a> &nbsp;·&nbsp;
  <a href="#download">Download</a> &nbsp;·&nbsp;
  <a href="#faq">FAQ</a> &nbsp;·&nbsp;
  <a href="#developer-guide">Developer Guide</a> &nbsp;·&nbsp;
  <a href="#support-and-recommendations">Support</a> &nbsp;·&nbsp;
  <a href="#acknowledgments">Acknowledgments</a>
</p>

<p>
  <sub>
    <a href="../README.md">简体中文</a> &nbsp;/&nbsp;
    <strong>English</strong> &nbsp;/&nbsp;
    <a href="README_ru.md">Русский</a> &nbsp;/&nbsp;
    <a href="README_fa.md">فارسی</a> &nbsp;/&nbsp;
    <a href="README_ja.md">日本語</a> &nbsp;/&nbsp;
    <a href="README_ko.md">한국어</a>
  </sub>
</p>

<br />

<img src="../snapshots/home.jpg" alt="Zaneon Desktop and Mobile Preview" width="100%" />

</div>

<br />

<a id="features"></a>
## Features

<table>
  <tr>
    <td width="50%" valign="top">
      <p><strong>Stable Performance &amp; Out of the Box</strong></p>
      <ul>
        <li>Well-rounded preconfigured permission handling, TUN mode, and managed routing — ready right after installation</li>
        <li>Deeply optimized memory and power usage: native cold start, Doze optimization, and smart auto-start/stop on mobile; low resident footprint on desktop</li>
        <li>Core-side config parsing and validation keep the UI non-blocking, paired with edge-case network resilience and dual validation for long-term stability</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <p><strong>Multi-Device Sync &amp; Deep Customization</strong></p>
      <ul>
        <li>Encrypted WebDAV backup &amp; multi-device sync, profile merging, and visual editing of parameters, nodes, and rules with instant effect</li>
        <li>Dynamically composable modular dashboard widgets, with cross-platform tray proxy-group controls and global hotkeys</li>
        <li>Material 3 dynamic color, pure-black mode, custom wallpapers, custom app icons/titles, and a variety of speed-test animations</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <p><strong>All-in-One Tools &amp; Script Extensions</strong></p>
      <ul>
        <li>First to build in exclusive rule lookup, plus streaming unlock tester, speedtest, DNS trace, route diagnostics, STUN/NAT check, iPerf3, and more</li>
        <li>Rust-powered high-performance <code>Code_forge</code> editor and high-performance script engine for handling large configuration files smoothly</li>
        <li>External JavaScript override scripts can automatically <a href="#script-ui">bind to visual UI toggles</a>, balancing advanced customization with convenience</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <p><strong>Platform Ecosystem &amp; Verifiable Security</strong></p>
      <ul>
        <li>Native desktop ARM64 support, dedicated <code>Compatible</code> builds for legacy CPUs, and full Android TV adaptation with QR code import</li>
        <li>Tracks upstream Mihomo core with Age-encrypted profile support; minimal permissions on every platform, zero ads, and zero background data collection</li>
      </ul>
    </td>
  </tr>
</table>

<br />

<a id="download"></a>
## Download

Download the latest release package for your platform from **[GitHub Releases](https://github.com/ZaneZhanghz/Zaneon/releases/latest)**:

| Platform | Minimum Requirement | Architectures / Variants | Notes |
| :--- | :--- | :--- | :--- |
| **Windows** | Windows 8.1+ | `x64` / `arm64` | built-in elevation handling |
| **macOS** | macOS 12.0+ | `Apple Silicon` / `Intel` | `.dmg` installer |
| **Linux** | Kernel 5.4+ | `x64` / `arm64` | Standard and legacy CPU `Compatible` builds |
| **Android** | Android 7.0+ | `ARMv8` / `ARMv7` / `x86_64` / `Universal` | `ARMv8` recommended for modern devices |
| **Android TV** | Android 7.0+ | `ARMv8` / `ARMv7` (32-bit) | Full TV remote navigation support |
| **HarmonyOS NEXT** | — | Android APK | Runs stably via [Droiton](https://harmonyos.cool/android-app) |


<br />

<a id="faq"></a>
## FAQ

<details>
<summary><strong>Legacy Hardware Compatible Builds &amp; Android Environment</strong></summary>
<br />

- **Android**: Requires Android 7.0+ — make sure sufficient background permissions are granted to prevent OS termination
- **Legacy Desktop CPUs**: Choose the corresponding `Compatible` build if your CPU lacks newer instruction sets
- **Security & Privacy**: Fully open-source and transparent, automatically built via CI/CD, with zero data collection

</details>

<details>
<summary><strong>Desktop Permissions &amp; TUN Virtual Interface</strong></summary>
<br />

- **Windows**: The installer handles administrator privileges automatically for everyday use
- **macOS / Linux**: Enter your system password when prompted to authorize the TUN virtual interface
- **Troubleshooting**: Ensure no other proxy client is occupying conflicting ports, and attach Debug logs when opening an issue

</details>

<details>
<summary><strong>macOS First-Launch Gatekeeper Warning</strong></summary>
<br />

Download the `.dmg` matching your architecture (Intel / Apple Silicon) and drag Zaneon into the `Applications` folder

As [an Apple Developer commercial certificate has not been purchased yet](https://support.apple.com/en-us/102445), use either method on first launch:

1. **Recommended**: Open `Finder → Applications`, **right-click Zaneon → Open**, then confirm **Open** in the dialog
2. **Alternative**: If blocked, go to `System Settings → Privacy & Security`, locate Zaneon, and click **Open Anyway**

Enter your password when prompted the first time you enable TUN mode to allow creating the virtual network interface

</details>

<details>
<summary><strong>Subscription Import Failures &amp; Troubleshooting</strong></summary>
<br />

- If import fails, try resetting your subscription link in your provider's dashboard first
- If the issue persists, verify node syntax with your provider; if it is a client bug, feel free to open a well-documented Issue

</details>

<br />

<a id="developer-guide"></a>
## Developer Guide

<details>
<summary><strong>Build from Source (Windows Example)</strong></summary>
<br />

- **OS**: Windows 10 or later
- **Prerequisites**: `Git`, `Visual Studio`, `Flutter 3.47.x`, `Golang`, `Inno Setup`, `Rust`

```bash
# Fetch dependencies
flutter pub get

# Build Core only
dart .\setup.dart windows --arch amd64 --out core

# Build full app (append --compatible for legacy CPU support)
dart .\setup.dart windows --arch amd64 --out app --compatible
```

Build artifacts are output to the `dist/` directory

</details>

<a id="script-ui"></a>
<details>
<summary><strong>Custom Override Script UI Integration</strong></summary>
<br />

Zaneon lets external JavaScript override scripts bind directly to built-in UI toggles. Taking AIsouler's [MyClash](https://github.com/AIsouler/MyClash) as an example, add this declaration at the top of your script:

```js
const Compatible_With_Bettbox = { ruleOptionsEnable: true }; // legacy marker name, kept for script compatibility
```

If your toggles include both policy groups and other options, declare policy group keys via `policyGroupOptions`; undeclared toggles are automatically grouped into the "Other Settings" submenu (all toggles appear flat if omitted or unmatched):

```js
const Compatible_With_Bettbox = {
  ruleOptionsEnable: true,
  // Must match the exact keys defined in ruleOptionsEnable
  policyGroupOptions: ['🚀 节点选择', '🛑 广告拦截'],
};
```

</details>

<br />

<a id="support-and-recommendations"></a>
## Support &amp; Recommendations

Zaneon is developed in the open at [github.com/ZaneZhanghz/Zaneon](https://github.com/ZaneZhanghz/Zaneon). Bug reports and feature requests are welcome in [Issues](https://github.com/ZaneZhanghz/Zaneon/issues). Zaneon carries no affiliate/referral links and no donation addresses; any such links in older copies belong to upstream Bettbox.

<br />

<a id="acknowledgments"></a>
## Acknowledgments


- **[Bettbox](https://github.com/appshubcc/Bettbox)**: Zaneon is a fork of Bettbox, licensed under GPL-3.0 — sincere thanks to the Bettbox authors and contributors
- **[FlClash](https://github.com/chen08209/FlClash)**: Zaneon originated from the excellent FlClash project — sincere tribute to the original author's pioneering work
- **[Mihomo](https://github.com/MetaCubeX/mihomo)**: Powerful and flexible proxy core
- **[Contributors](https://github.com/ZaneZhanghz/Zaneon/graphs/contributors)**: Thanks to everyone who contributes code, reports issues, and helps build the community

Special thanks to these inspiring open-source projects: [Zashboard](https://github.com/Zephyruso/zashboard), [CMFA](https://github.com/MetaCubeX/ClashMetaForAndroid), [Sparkle](https://github.com/xishang0128/sparkle), [SFA](https://github.com/SagerNet/sing-box-for-android), [HUSI](https://github.com/xchacha20-poly1305/husi), [V2rayN](https://github.com/2dust/v2rayN), [Bett-rules](https://github.com/appshubcc/bett-rules)

<br />

## Star History

<p align="center">
  <a href="https://www.star-history.com/?repos=ZaneZhanghz%2FZaneon&type=timeline&legend=top-left">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=ZaneZhanghz/Zaneon&type=date&theme=dark&legend=top-left" />
      <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=ZaneZhanghz/Zaneon&type=date&legend=top-left" />
      <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=ZaneZhanghz/Zaneon&type=date&legend=top-left" />
    </picture>
  </a>
</p>

## License

This project is licensed under the [GPL-3.0 License](../LICENSE)
