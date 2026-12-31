# S26h — Offline Root Rotation and Emergency Recovery

S26h defines immutable offline root-anchor transitions for calibration trust.

## Planned rotation

A normal rotation authorization is signed by both the currently pinned root and the proposed new root. The second signature is proof of possession. The canonical payload binds the generation, old and new root IDs, new public-key bytes, activation time and expiry. A transition is accepted only when the current root matches, generation strictly increases, activation has arrived, authorization has not expired, and both signatures verify.

## Emergency recovery

A separate recovery root is pinned out of band. Emergency recovery is authorized by that independent recovery root and the proposed replacement root; the potentially compromised active root is not required to sign. The authorization binds the compromised root ID, recovery root ID, replacement key, generation, reason and validity window.

## Persistence and operational requirements

Transitions return a new immutable anchor store. The host must atomically persist the new active root, recovery root, root generation, trust-manifest generation and revocation ledger state before exposing the new root. Storage must enforce compare-and-swap and anti-rollback. The recovery root must be kept offline and operationally separated from the active root.

This contract does not provide a secure-storage implementation, hardware-backed monotonic counter, root ceremony, revocation broadcast, or protection against compromise of both active and recovery roots. Recovery-root rotation requires an out-of-band application update or a separately reviewed multi-authority protocol. Production hosts must not silently fall back to the previous root after a transition.

