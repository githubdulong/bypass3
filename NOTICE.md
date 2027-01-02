# NOTICE — Upstream references

Unlimit3 (Bypass3) is an independent app. Its kernel-exploit / sandbox-extension /
signed-offsets machinery is derived from the projects below; all credit and
license obligations belong to them.

| Project | URL | What this project uses | License |
|---|---|---|---|
| rooootdev/lara | https://github.com/rooootdev/lara | Upstream project: 3-app bypass approach, sandbox-extension handling, kernel-exploit infrastructure | see upstream repo |
| Ping-2o/lara-f2 | https://github.com/Ping-2o/lara-f2 | ANE F2 kernel read/write chain, signed offsets profile flow, post-exploit modules | see upstream repo |
| Ping-2o/ios-offsets-db | https://github.com/Ping-2o/ios-offsets-db | Per-device / per-build Ed25519-signed offsets profiles served from `lara-f2-profiles.pages.dev` | see upstream repo |
| Terminus / Revealer team | https://github.com/Revealer-team/Terminus | ANE exploitation, compiler-clone transport, KASLR resolution, kernel R/W research | GPL-3.0 (see `Sources/KExploit/LICENSE_Terminus*.txt`, `NOTICE_Terminus.txt`) |
| opa334/ChOma, XPF | https://github.com/opa334/ChOma | Kernel image parsing and related components | MIT |
| AlfieCG/libgrabkernel2 | https://github.com/AlfieCG/libgrabkernel2 | Kernelcache acquisition component | MIT |
| Siguza/libkrw | — | libkrw kernel read/write interface convention | — |

Notes:

- `Sources/KExploit/RemoteProfileUpdater.swift` is adapted from
  `Ping-2o/lara-f2` (`lara/classes/RemoteProfileUpdater.swift`) and fetches
  profiles from the lara-f2 profile service
  (`https://lara-f2-profiles.pages.dev/v1`, fallback
  `https://lara-f2.pages.dev/v1`).
- The signed offsets profiles are generated, signed and published by
  `Ping-2o/ios-offsets-db`; this app only downloads and verifies them.
- Derived code under `Sources/KExploit/` follows the licenses of its upstream
  projects (Terminus parts GPL-3.0).
