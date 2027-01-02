package tech.kayys.jezaku.identity;

import java.time.Instant;

record TrustedDeviceRecord(
        String userId,
        String deviceId,
        String platform,
        String deviceName,
        boolean trusted,
        Instant createdAt,
        Instant updatedAt) {
    TrustedDeviceRecord withTrusted(boolean trusted, Instant updatedAt) {
        return new TrustedDeviceRecord(userId, deviceId, platform, deviceName, trusted, createdAt, updatedAt);
    }
}
