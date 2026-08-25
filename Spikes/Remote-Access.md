# Remote Access

Research and decision trail for how AutoButler devices get reached from outside the home
network. Spans issues #862, #863, #864, #865, #866, #931, #968 (epic #498, design doc
`docs/design/zero-config-remote-access.md`).

## The constraint that shapes everything

AutoButler devices sit behind whatever router the user already has — we don't control it, and we
can't assume port forwarding, a public IP, or CGNAT-free service. That single fact rules out most
of the obvious answers and is why this took seven tickets to settle.

## UX requirements first (#865)

Before comparing tech, the UX bar was defined explicitly:

- **Zero-touch setup for the common case.** No port forwarding, no router admin, no third-party
  account, no terminal. One toggle in Settings ("Enable remote access") is the acceptable
  first-time action.
- **One-time device pairing is fine** for a *new* device (phone, laptop) — a QR code or short
  code, same pattern as 1Password or Tailscale.
- **Transparent local/remote switching** — fast path on the home WiFi, tunnel automatically when
  away, user never picks a mode.
- **Graceful offline state** — a clear "your AutoButler isn't reachable" message, not a spinner
  or a cryptic error.
- **Per-device authorization and revocation** — losing a phone means revoking it from another
  trusted device, immediately.
- **No mandatory third-party account** for basic functionality.

Everything below was judged against this list.

## Research: how Firewalla does it (#863)

First pass concluded Firewalla's remote access was *just* a WireGuard/OpenVPN server on the
device — which needs a public IP and port forwarding, and doesn't work behind CGNAT. That would
have made Firewalla a non-model for us.

**That first pass was wrong.** A follow-up dig into Firewalla's actual open-source code
([firewalla/firewalla](https://github.com/firewalla/firewalla)) found a second, primary
mechanism it had missed:

- **Cloud relay via `encipher.io`** — the device holds a persistent **outbound** Socket.IO
  WebSocket to Firewalla's cloud. Outbound-only means it works through CGNAT and any NAT/firewall
  with zero configuration. End-to-end encrypted with device-generated RSA keys (the relay only
  ever sees encrypted blobs). This is Layer 1 — what makes the box "just set itself up."
- **FRP tunnel relay** — a secondary mechanism (`frpc`/`frpd`) used to expose specific services
  (their API port, VPN port) through NAT without port forwarding.
- **Direct VPN (WireGuard/OpenVPN)** — the *optional* full-tunnel mode, which is the one that
  does require port forwarding. This is what the first research pass found and mistook for the
  whole picture.

Takeaway: Firewalla's "it just worked" reputation comes from the cloud relay, not the VPN server.
The VPN server is the power-user path layered on top.

## Comparing the options (#864)

| Approach | CGNAT? | Zero-config? | 3rd-party account? | Infra cost | Self-hostable? |
|---|---|---|---|---|---|
| Cloud relay (Firewalla model) | ✅ | ✅ | No | Low (one relay) | ✅ |
| Tailscale tsnet + Headscale | ✅ (DERP fallback) | ❌ needs a coordination server | No (self-hosted Headscale) | Medium (VPS) | ✅ |
| Plain WireGuard | ❌ | ❌ | No | None | ✅ |
| ZeroTier | ✅ | Partial | ZeroTier account (or self-hosted controller) | Free tier | Partial |
| Cloudflare Tunnel | ✅ | Partial | CF account | Free tier | ❌ — ruled out on privacy principle |

Plain WireGuard and Cloudflare Tunnel were both ruled out early: the first doesn't solve CGNAT,
the second means all traffic transits Cloudflare's edge, which conflicts with the
no-data-leaves-the-house premise.

## Where the recommendation landed — and where it's still split

Two different final recommendations came out of #866, and they disagree on sequencing:

**Recommendation A — Tailscale tsnet + self-hosted Headscale, ship first.**
Embed `tsnet` (Tailscale as a Go library, no separate daemon) directly in the AutoButler binary.
Run our own Headscale coordination server so users never see a Tailscale account or an auth key.
DERP relay (Tailscale's, initially) handles CGNAT transparently. This is the path that actually
shipped — see **Implementation status** below.

**Recommendation B — lightweight custom relay first, Tailscale later.**
Build a small WebSocket relay (control-plane only — commands and status, not bulk file transfer),
mirroring Firewalla's cloud-relay layer more directly. Treat Tailscale/tsnet as a **Phase 2**
data-plane upgrade for large file transfers, since standing up Headscale + provisioning is more
infrastructure than a stateless relay needs for an MVP.

The tension: A gets NAT traversal, encryption, and revocation for free from a proven stack, at
the cost of running Headscale from day one. B ships a much smaller MVP but means building and
securing a custom relay protocol ourselves, then still doing the tsnet work later anyway. This
was never explicitly reconciled in the tracked history — A is what got built (see below), but B's
argument for a lighter MVP wasn't refuted, just not chosen first.

## Implementation status (as of #931)

Recommendation A shipped. Real code: `pkg/util/remoteutil/remoteutil.go`, configured via the
`AUTOBUTLER_HEADSCALE_URL` env var (production default was an AutoButler-operated Headscale
instance at `http://165.227.215.101:8080` — needs TLS before general release).

Three connectivity scenarios need to keep working, and only the first is fully validated:

1. **AutoButler's own Headscale network** (the default, zero-config path) — implemented, TLS on
   the control server still outstanding.
2. **User's existing Tailscale account** ("bring your own tailnet") — `tsnet` should be able to
   point `ControlURL` at `https://controlplane.tailscale.com` instead of our Headscale, but this
   needs explicit end-to-end validation: does a system Tailscale daemon already running on the
   same box conflict with our in-process `tsnet` node (it's userspace WireGuard, so in theory no),
   and does the UI correctly surface the resulting `100.x.x.x` / `*.ts.net` address.
3. **Direct socket / NAT hole-punch, no VPN at all** — not implemented, filed as spike-only.
   Options considered: `libp2p` (heavy dependency), a custom TURN-style relay (same shape as
   Firewalla's cloud relay, without a coordination server), or deferring entirely since `tsnet`
   already solves NAT traversal via DERP. Recommendation was to assess real user demand before
   building this.

## Mobile embedding (#968)

For genuine peer-to-peer performance (vs. routing through a relay), the plan is to compile tsnet
into a native `.aar` (Android) / `.xcframework` (iOS) via `gomobile bind` and call it from Flutter
over a method channel.

- **Android** — needs the `VpnService` permission; one-time system dialog, then fully transparent.
  Lower complexity, do first.
- **iOS** — needs Apple's Network Extension entitlement (Tailscale itself ships this way, so it's
  known-possible, but expect App Store review scrutiny).
- **Desktop** — no special entitlements, simplest of the three.

Not started as of the last tracked update. Open questions: `gomobile bind` feasibility against
the current tsnet version, and IPA/APK size impact of bundling it.

## Prior art: how openGym handles this

[openGym](https://gitlab.com/DuarteSantos8/opengym) — a self-hosted workout tracker — takes the
opposite approach worth noting as a contrast, not a recommendation:

- **Ships no remote-access mechanism at all.** DNS, TLS, and tunneling are entirely
  bring-your-own: the README points self-hosters at Cloudflare Tunnel, Caddy (automatic Let's
  Encrypt), or Traefik/nginx/NPM — pick one, point your own domain at it.
- **The reason it needs a real domain isn't a networking design choice — it's WebAuthn.**
  Passkeys are bound to an exact hostname (`RP_ID`) and only work over HTTPS (with a `localhost`
  exception), so a plain LAN IP simply can't complete a passkey prompt from another device. Remote
  reachability is a side effect of the auth method, not a feature they built.
  AutoButler's WebAuthn spikes (`Spikes/Post-Quantum-Cryptography.md`) will hit the same
  `RP_ID`/origin binding once passkey login lands — worth keeping in mind for scenario 2 above,
  since a Headscale-assigned `*.ts.net` hostname changing would invalidate existing passkeys the
  same way changing `RP_ID` does for openGym.
- **No mesh VPN, no coordination server, no relay** — it explicitly suggests layering a VPN or an
  auth proxy (Authelia, Cloudflare Access) *in front of* whichever reverse proxy you picked, as an
  optional extra, not something it provides.
- **Falls back to a LAN-only "guest mode"** with no passkey and no sync (data stays in that one
  browser) for people who don't want remote access at all — conceptually adjacent to
  quark#1581 (local-only file explorer mode, no device required).

The takeaway: openGym pushes 100% of the DNS/TLS/tunneling complexity onto the self-hoster, which
is a reasonable choice for a project with no dedicated infra budget, but is exactly what the UX
requirements in #865 ruled out for AutoButler. It's a useful data point for "what happens if we
did nothing," not a design to imitate.

## Open threads

- Reconcile Recommendation A vs. B above, or explicitly close B out as superseded.
- TLS on the Headscale control server (blocking general release per #931).
- Validate scenario 2 (bring-your-own Tailscale) end-to-end.
- Decide whether scenario 3 (VPN-free hole-punch) is worth building at all.
- `gomobile bind` mobile embedding (#968) — not started.
