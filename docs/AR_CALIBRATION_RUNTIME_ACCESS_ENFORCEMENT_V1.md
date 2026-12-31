# S26j — Calibration Runtime Access Enforcement

S26j adds a supported precision-sensitive access gateway over the S24 exact-identity registry, S26e profile proof gate and S26i atomic trust runtime.

## Supported access path

Use `ARCalibrationRuntimeAccess.resolve(request)` to obtain an `ARTrustedCalibrationLease`. It returns no lease unless:
- the trust runtime has completed restore;
- the manifest root ID matches the currently active offline root;
- publisher and reviewer keys pass purpose, validity, retirement/revocation and manifest freshness checks;
- the publisher signature verifies over the raw evidence digest;
- the reviewer signature verifies over the exact S25 canonical approval attestation, reconstructed from the selected profile's ID/version, full camera/frame identity, image-geometry fingerprint, calibration/expiry times, evidence digest, validation session and reviewer identity/time;
- the revocation ledger accepts the exact profile version and digest;
- the trust snapshot revision has not changed during asynchronous verification.

The reviewer attestation comparison is exact, not merely a check that an arbitrary payload has a valid reviewer signature. UTC timestamp formatting follows Java `Instant.toString()` fractional-second normalization.

## Lease and cache behavior

A lease carries the trust revision and publisher/reviewer signing provenance. `isCurrentAt` checks that the runtime revision is unchanged, active root still matches the manifest, both signing keys remain trusted, the profile validity interval remains current and revocation state still allows the profile. Consumers must call it immediately before applying calibration data.

`ARTrustedCalibrationProfileCache` deliberately stores request providers, not usable calibration objects. Each read obtains a fresh request and re-runs the complete trusted resolver. It does not return a stale previously resolved profile after root rotation, manifest replacement, key revocation or profile revocation. The host should supply a request provider that refreshes sensor observation and request time for each read.

## Bypass boundary

The low-level `ARCalibrationProfileRegistry.resolve` is marked deprecated and documented as exact-identity selection only; it does not verify signatures, trust roots or revocation. Existing direct callers can still compile for compatibility, so this is a migration boundary rather than a language-level access-control guarantee. Precision-sensitive consumers must use `ARCalibrationRuntimeAccess`; code review and host architecture should prohibit direct registry resolution and direct cached-profile use.

The package cannot revoke a calibration object already copied by a caller. Consumers must retain the lease rather than extracting and persisting raw resolved values, and must re-check the lease immediately before each precision-sensitive operation. A trust revision change invalidates the lease.

## Validation boundaries

Contract tests cover restore gating and fresh re-resolution on every cache read. Full profile fixtures should additionally validate Java/Dart S25 signature interoperability and all timestamp precision cases. Flutter tests, analyzer, formatter and backend-generated interoperability fixtures must pass before merge. Host integration must audit every calibration cache and consumer for bypasses; no production application audit is claimed by this package change.


### Timestamp interoperability boundary

S25 reviewer attestations use Java `Instant.toString()`. The Flutter model currently carries `DateTime` values with microsecond precision. The resolver parses the three signed timestamp fields and requires canonical Java formatting plus exact equality to the profile's UTC `DateTime`. Attestations containing non-zero sub-microsecond nanoseconds cannot be represented losslessly by `DateTime` and are rejected. The backend-generated interoperability fixture must cover zero, millisecond, microsecond and nanosecond timestamps; if production timestamps need non-zero nanoseconds, the profile model must preserve their original canonical strings rather than weakening this comparison.


### Lease use and request clocks

`isCurrentAt` is a fast trust-state check; it does not independently query the mutable in-memory S24 registry. Before applying a lease, consumers should call `ARCalibrationRuntimeAccess.revalidate` with a freshly built request. That reruns exact profile selection, proof verification and revocation checks. The resolver also requires a UTC request time within five seconds of its injected current UTC clock and rechecks profile validity/calibration age against that current clock.


The resolver contract test now includes a valid signed-profile fixture and a negative case where the reviewer signature is accepted by the test primitive but the attestation names a different profile. The binding layer must reject that payload before accepting the signature.
