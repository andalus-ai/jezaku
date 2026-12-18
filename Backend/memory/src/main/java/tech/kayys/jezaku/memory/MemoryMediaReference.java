package tech.kayys.jezaku.memory;

record MemoryMediaReference(
        String mediaId,
        String ownerId,
        String mediaUrl,
        String thumbnailUrl,
        String status,
        String moderationStatus,
        String purpose,
        String contentType,
        Long durationMillis) {
    /** A reference whose content type and length are not known (photos, external links). */
    MemoryMediaReference(
            String mediaId,
            String ownerId,
            String mediaUrl,
            String thumbnailUrl,
            String status,
            String moderationStatus,
            String purpose) {
        this(mediaId, ownerId, mediaUrl, thumbnailUrl, status, moderationStatus, purpose, null, null);
    }
}
