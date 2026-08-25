# Quark Wiki

Reference material that doesn't belong in code comments or the issue tracker's noise, but is
worth keeping around and easy to find.

## Testers

If you want to be a tester (and are not an employee of our company),
[use this link](https://testflight.apple.com/join/pPjNNtXQ) to enter our beta through
[TestFlight](https://developer.apple.com/testflight/).

## Architecture

Design decisions about how the system is built — the shape we're aiming at and why, kept
separate from the research write-ups below.

- [Worker Queues](Architecture/Worker-Queues.md) — moving mutations off the HTTP handler and onto
  an ordered task queue: mutable vs. immutable split, the two-layer channel pattern, why 202 is
  the contract, and what the front end does with it

## Spikes

Findings from research/design tickets — the "we looked into X, here's what we found" write-ups,
pulled out of individual issues into one place per topic so the reasoning survives past the
ticket closing.

- [Remote Access](Spikes/Remote-Access.md) — Firewalla research, the tsnet/Headscale decision,
  what's actually shipped vs. still open, and how openGym (a comparable self-hosted project)
  handles the same problem
- [Post-Quantum Cryptography](Spikes/Post-Quantum-Cryptography.md) — what's already PQ-safe,
  what needs ML-DSA for WebAuthn signing, what Go 1.24+ already gives us for free
- [Pre-Built Raspberry Pi OS Image](Spikes/Raspberry-Pi-OS-Image.md) — cloud-init vs. custom
  image, CI build pipeline, Pi Imager catalogue
- [Encrypt Data in Motion](Spikes/Encrypt-Data-In-Motion.md) — local-network TLS options, the
  self-signed cert / native-vs-web tradeoff
- [Low-Cost ARM Hardware Options](Spikes/ARM-Hardware-Options.md) — ODROID-C4 + eMMC
  recommendation vs. Pi/Radxa/Orange Pi alternatives (research ongoing, issue #1580 still open)

New spike write-ups go under `Spikes/`, one page per topic (not one page per issue) — link back
to the issue number(s) the findings came from.
