# Low-Cost ARM Hardware Options

Findings from issue #1580 (still open — this page reflects Brandon's research comment, not a
final closed decision). Question: what's the best low-cost ARM SBC to ship or recommend as the
hardware AutoButler runs on, as an alternative to "bring your own Raspberry Pi"?

## Reframe: the real reliability lever is boot media, not the board

The common "these boards die" complaint is almost always microSD corruption from unclean power
loss, not the SBC itself failing. Consumer microSD controllers handle sudden power cuts badly.
That points at **eMMC vs. microSD** as the thing that actually matters for reliability — not
picking a beefier board.

## Recommendation: ODROID-C4 (2GB) + 8GB eMMC module

| | |
| --- | --- |
| Board | ODROID-C4 2GB — $50 |
| Boot storage | 8GB eMMC module — $27 |
| **Total** | **~$77/unit** |
| CPU | Quad-core Cortex-A55 @ 2.0GHz, no throttling on stock heatsink |
| USB | 4x USB 3.0 (shared root hub), ~340MB/s with a UAS SSD |
| Ethernet | Gigabit, ~1Gbps real-world (iperf-tested) |
| OS support | Armbian, officially supported at standard tier, current images on kernel 6.18 (Ubuntu 26.04 / Debian 13) |
| In production | Since 2020, no EOL signal, Hardkernel is a stable vendor |

**Why eMMC over microSD:** a proper onboard controller instead of a cheap SD card controller —
real wear-leveling, much better behavior on power-loss interruption. It's also a fixed module, not
a card that can work loose over months sitting in someone's house.

**Why the smallest eMMC option (8GB), not bigger:** the design intent is that users store real
data on the external drive, not the board. 8GB comfortably fits OS + the Go binary + the embedded
Flutter web build with room for logs/updates, but is deliberately too small to double as a data
drive. Worth pairing with a read-only/overlay root filesystem to enforce that in software too, not
just by running out of space.

**Video:** direct-play (no transcode) to multiple devices isn't a concern — gigabit Ethernet has
10x the headroom two simultaneous 4K streams need. Thumbnail generation is image-only and cached
(not video transcode), so the C4's CPU is never asked to do real-time video encode, which is the
one workload it would actually struggle with. No need to size up.

## Other boards considered

- **Raspberry Pi 4/5 (2GB)** — well-supported baseline, but 2026 memory-driven price hikes have
  eroded its cost advantage, and it's still SD-card-first by default.
- **Radxa ROCK 5C Lite (2GB)** — ~$30, USB3 + GbE, has an eMMC option. Closest competitor. More
  CPU/NPU than needed for this workload; RK3588S2 is newer silicon with some rougher driver edges.
  Worth an actual bench-off against the C4 before ruling it out.
- **Orange Pi 3B (2GB)** — cheapest option (~$30–35) with USB3 + GbE + an eMMC socket, but
  support quality and SKU longevity are less consistent than Hardkernel/Radxa. Would need more
  validation before committing to it at volume.
- **Libre Computer Le Potato/Sweet Potato** — cheap, rock-solid Linux support, but **no USB3, no
  Gigabit Ethernet** (10/100 only). Ruled out — the throughput requirement is a hard no.
- **ODROID N2+/M2, NanoPi, Banana Pi** — ruled out: overkill, less consistent support, or a
  smaller community, respectively.

## Open items before committing to this at volume

1. Bench actual thumbnail-generation throughput on a large first sync (e.g. 10k photos) to
   confirm the C4 doesn't fall behind.
2. Validate the Armbian build against the C4's eMMC module specifically — there's forum chatter
   about C4/HC4 boot quirks on recent kernels that needs to be shaken out before shipping
   pre-flashed units.
3. Confirm $77/unit still beats a Pi-based alternative at current (inflated) memory pricing —
   likely yes, but worth the concrete math before it's a stated fact.

## Cross-reference

Complements `Spikes/Raspberry-Pi-OS-Image.md` — that spike's approach (Ubuntu 24.04 + `linux-raspi`
kernel, cloud-init or custom `.img.xz`, Pi Imager catalogue) is Pi-specific. If the C4 or another
non-Pi board is adopted, the image-build story needs a second pass — Armbian's build tooling and
image format differ from the Ubuntu Pi image path documented there.
