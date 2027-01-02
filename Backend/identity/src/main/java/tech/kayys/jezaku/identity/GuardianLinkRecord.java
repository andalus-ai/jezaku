package tech.kayys.jezaku.identity;

import java.time.Instant;

record GuardianLinkRecord(
        String id,
        String childUserId,
        String guardianUserId,
        String guardianEmail,
        String note,
        String status,
        Instant createdAt,
        Instant updatedAt) {
    GuardianLinkRecord approve(String guardianUserId, Instant updatedAt) {
        return new GuardianLinkRecord(id, childUserId, guardianUserId, guardianEmail, note, "approved", createdAt,
                updatedAt);
    }
}
