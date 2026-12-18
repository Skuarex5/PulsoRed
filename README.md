# PulsoRed

PulsoRed is a Windows terminal app for checking connection quality, finding bandwidth-heavy apps, and comparing DNS providers on Ethernet or Wi-Fi. The interface is available in English and Spanish.

## Quick start

Open **PowerShell** and paste this command to run PulsoRed without cloning the repository or installing anything.

```powershell
(irm https://raw.githubusercontent.com/Skuarex5/PulsoRed/main/PulsoRed.ps1).TrimStart([char]0xFEFF) | iex
```

This downloads and runs the latest [script on main](https://github.com/Skuarex5/PulsoRed/blob/main/PulsoRed.ps1) in memory. Only run it if you trust the source. `TrimStart` removes a leading byte order mark for Windows PowerShell 5.1.

Choose **2** for English or **1** for Spanish. Then choose **1** on the Home screen for an eight-second connection check. It leaves your settings unchanged.

![PulsoRed Home screen with five options](docs/home.png)

| Home | What you can do |
| --- | --- |
| **1** | Check router response, typical ping, and peak ping. |
| **2** | See which apps use your connection. |
| **3** | Set priorities and limits, view rules, or undo changes. |
| **4** | Investigate lag, test under load, view history, and manage DNS. |
| **5** | Compare DNS and check Windows TCP settings. Review the plan before applying it. |

**Controls** — Type a number and press **Enter**. Use **0** to go back or exit from Home. In the live monitor or an active profile, press **0** without Enter. In English, confirm with **Y** or decline with **N**.

**Compatibility** — Tested on Windows 10 Enterprise LTSC with Windows PowerShell 5.1 and Ethernet. The network tools use IPv4. For changes, right-click `PulsoRed.cmd` and select **Run as administrator**. NetLimiter 5 is optional. Windows utilities and system messages may follow your system language.

<details>
<summary>Run a local copy or a pinned version</summary>

### From the project folder

Keep `PulsoRed.cmd` and `PulsoRed.ps1` together. Double-click **PulsoRed.cmd** or run the following command in PowerShell.

```powershell
& ([scriptblock]::Create((Get-Content -LiteralPath .\PulsoRed.ps1 -Raw -Encoding UTF8)))
```

### From a specific GitHub commit

Review the [pinned script](https://github.com/Skuarex5/PulsoRed/blob/2af85487279d2d0f785719e5b812ee698578d902/PulsoRed.ps1) before running it.

```powershell
$url = 'https://raw.githubusercontent.com/Skuarex5/PulsoRed/2af85487279d2d0f785719e5b812ee698578d902/PulsoRed.ps1'
$code = (Invoke-RestMethod -Uri $url).TrimStart([char]0xFEFF)
& ([scriptblock]::Create($code))
```

Append `-SinMotor` to the execution line to use only the Windows features.

</details>

## Automatic optimization

Choose **5** from Home. PulsoRed measures DNS response times on the active adapter and checks TCP receive window auto-tuning. It may recommend keeping your current settings. If it finds a change, you can review and confirm the plan once.

- **DNS** — PulsoRed preserves manually configured DNS. For automatic DNS, it considers your current servers, Cloudflare, Google, and unfiltered Control D. A candidate must answer every query. If your current DNS also answers every query, the improvement must exceed both 3 ms and 10% of its score.
- **TCP** — PulsoRed proposes **Normal** only when receive auto-tuning is disabled locally and unmanaged by Group Policy. This setting affects the whole PC.
- **Recovery** — Choose **3 → 7** to review recovery options. You can restore the first DNS backup for an adapter or undo a TCP change made by PulsoRed. Each recovery step asks for confirmation.

**Before switching DNS**, consider whether you use a VPN, internal hostnames, or network filtering. Applying a provider sets manual IPv4 DNS on the adapter. That setting can follow the adapter to other networks. Faster DNS lookups do not guarantee lower game ping.

## Advanced options

Choose **4** from Home. Each path below starts at Home.

![Advanced options on Ethernet](docs/avanzadas.png)

| Path | Tool |
| --- | --- |
| **4 → 1** | Measure ping for 5–900 seconds, set alerts, and optionally export a CSV to your user folder. |
| **4 → 2** | Compare idle, download, and upload latency. |
| **4 → 3** | Check the adapter, link speed, MTU, DHCP, errors, discarded packets, and DNS. Open Network Connections or trace up to ten hops to Cloudflare. |
| **4 → 4** | Probe IPv4 packet sizes without fragmentation toward Cloudflare and Google, up to the adapter MTU or 1,500 bytes, whichever is lower. The test leaves MTU unchanged. |
| **4 → 5** | Compare results by date and target. P95 changes appear for matching adapter names and targets. Optionally save history to `%LOCALAPPDATA%\PulsoRed\historial.csv`. |
| **4 → 6** | Compare, change, or restore IPv4 DNS. |
| **4 → 7** | Estimate overlap on 2.4 GHz channels 1, 6, and 11 at 20 MHz. This appears only when Wi-Fi is the primary connection. Windows must allow access to nearby networks. Visible radio counts cannot measure actual channel utilization. |

<details>
<summary>Read the latency results</summary>

The quick check uses the external target with the most replies, breaking ties by lower median ping. For intermittent lag, compare one minute at idle with one minute during your usual activity using **4 → 1**.

![Example latency test with five samples and a summary by target](docs/diagnostico.png)

| Reading | Meaning |
| --- | --- |
| Router, Cloudflare, Google | Round-trip times in milliseconds. Compact mode uses LAN, CF, and G. |
| Yellow reading | Above 10 ms to the router or above the external alert threshold, which defaults to 50 ms. |
| Red dash | No valid reply within 900 ms. A missed ping alone cannot establish application packet loss. |
| Median and P95 | The median is typical latency. At least 95% of valid replies were at or below P95. |
| Jitter | Average absolute difference between consecutive valid replies, shown in wide mode. |
| Down and Up | Adapter traffic in Mbps. The link speed in the header describes the local connection. |

If router latency rises, check the cable or Wi-Fi signal first. If the router stays stable while both external targets slow down, compare those times with traffic on this PC and other devices. With NetLimiter, PulsoRed can identify the busiest app during alerts. Timing alone cannot establish the cause.

### Load test

**4 → 2** transfers **40 MB down and 12 MB up**, plus headers, through [Cloudflare](https://github.com/cloudflare/speedtest) after confirmation. It can cause lag and counts toward your data allowance. Avoid running it during games or calls.

The load test and adaptive profile send six probes each to 1.1.1.1, 8.8.8.8, and 9.9.9.9. A target needs at least five replies. PulsoRed chooses the most responsive target, breaking ties by lower median latency. The load test uses that target for all three phases.

If average latency rises by more than 30 ms with enough reliable samples, PulsoRed may suggest a background cap of 90% of the observed speed. You decide whether to set it.

</details>

<details>
<summary>Compare and change DNS</summary>

Choose **4 → 6 → 7** to compare providers without changing settings. PulsoRed queries five public domains on every listed IPv4 server, including secondary servers. Providers receive those test names. The test does not read your browsing history.

![Example DNS comparison showing successful queries, median, and P90](docs/comparativa.png)

PulsoRed ranks complete results using **70% median + 30% P90**. Lower scores are better. P90 gives slower replies some weight. Caching can favor the router, so repeat the test at different times. The ranking measures lookup speed. Consider privacy and filtering separately.

![DNS providers and recovery controls](docs/dns.png)

| DNS menu | Provider or action |
| --- | --- |
| **1** | [Cloudflare](https://developers.cloudflare.com/1.1.1.1/ip-addresses/) · 1.1.1.1 and 1.0.0.1 |
| **2** | [Google Public DNS](https://developers.google.com/speed/public-dns/docs/using/) · 8.8.8.8 and 8.8.4.4 |
| **3** | [Quad9](https://docs.quad9.net/services/) · 9.9.9.9 and 149.112.112.112 · threat protection |
| **4** | Enter one or two custom IPv4 servers. |
| **5** | Obtain DNS automatically through DHCP. |
| **6** | Restore the first backup for this adapter. |
| **7** | Compare DNS servers. |
| **8** | Clear the Windows DNS cache. |
| **9** | Choose another network adapter. |
| **10** | [OpenDNS](https://www.opendns.com/setupguide/?device=linksys) · 208.67.222.222 and 208.67.220.220 |
| **11** | [Control D](https://docs.controld.com/docs/free-dns) · 76.76.2.0 and 76.76.10.0 · unfiltered |
| **12** | [AdGuard](https://adguard-dns.io/en/blog/adguard-dns-new-addresses.html) · 94.140.14.14 and 94.140.15.15 · ad and tracker filtering |
| **13** | [CleanBrowsing](https://cleanbrowsing.org/filters) · 185.228.168.9 and 185.228.169.9 · security filter |

To apply a provider, run as administrator, open **4 → 6**, check the adapter, select the provider number, and confirm with **Y**. PulsoRed stores the first backup in `%LOCALAPPDATA%\PulsoRed`. If verification fails, it attempts to restore the previous settings. IPv6 stays unchanged. A VPN, secure browser DNS, or company policy may use different servers.

</details>

## App usage and priorities

Choose **2** to view traffic. Without NetLimiter, open the **Network** tab in Windows Resource Monitor. With NetLimiter 5, PulsoRed refreshes the list every second and sorts by combined download and upload traffic. A full green bar marks the busiest app, even when the connection has spare capacity.

![Example app usage with relative traffic bars](docs/consumo.png)

<details>
<summary>Set priorities, limits, and temporary profiles</summary>

| Path | Action | Requires |
| --- | --- | --- |
| **3 → 1** | Mark outgoing traffic with DSCP or cap an app's upload. | Windows NetQoS |
| **3 → 2** | Start a temporary profile. | NetLimiter 5 |
| **3 → 3** | Create a group with shared limits or priority. | NetLimiter 5 |
| **3 → 4** | View existing rules. | Windows or NetLimiter |
| **3 → 5** | Remove a Windows rule created by PulsoRed. | Windows NetQoS |
| **3 → 6** | Remove a PulsoRed group and its rules. | NetLimiter 5 |
| **3 → 7** | Type `REMOVE` to remove listed PulsoRed rules in English. DNS and TCP recovery have separate prompts. | Administrator |

Persistent rules remain after exit. DSCP depends on network support and cannot reserve bandwidth. PulsoRed changes settings on this PC only. Existing rules and other devices can affect results.

### Temporary profiles

![Six temporary profiles](docs/perfiles.png)

Run as administrator with NetLimiter priorities enabled. Gaming, Streaming, Work, and Downloads suggest open apps and assign high priority to your selection. Balanced uses normal priority. You can also select apps manually.

**Adaptive gaming** assigns critical priority to main apps and low priority to background apps. Enable the NetLimiter limiter, choose both groups, and enter shared background caps in Mbps. Press Enter to skip a cap.

- The threshold is the second-fastest baseline reply plus 30 ms.
- Two consecutive slow replies while background traffic reaches at least half an active cap reduce caps by ten percentage points, down to 50% of their initial values.
- Four stable replies restore five percentage points, up to 100%. A missed reply resets the streak.

Profiles last 1–180 minutes. Press **0** to stop early. PulsoRed attempts to remove temporary groups when the profile ends. If you close the terminal abruptly, check **3 → 4** and remove leftover groups with **3 → 6**.

</details>

---

Screenshots show PowerShell output with sample data. For full tables, use a terminal at least 80 columns wide and a monospaced font. Colors depend on the terminal theme.
