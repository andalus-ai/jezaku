package tech.kayys.jezaku.memory;

import jakarta.ws.rs.BadRequestException;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.format.DateTimeParseException;
import java.util.Base64;
import java.util.Collection;
import java.util.Comparator;
import java.util.List;

/**
 * A position in the global feed order: newest capture first, ties broken by the larger memory id first.
 *
 * <p>The cursor is a keyset (the last candidate already examined), not an offset, so a page boundary stays correct
 * while memories are added or removed between requests. It carries only a capture time and a memory id, nothing
 * about the viewer, and the service never trusts it for access: every page is filtered again for the caller.
 * The encoded form is opaque to clients ({@code v1|<capturedAt>|<id>}, base64url).
 */
record MemoryFeedCursor(Instant capturedAt, String id) {
    private static final String VERSION = "v1";
    private static final int MAX_ENCODED_LENGTH = 512;

    /** Feed order: newest first, then larger id first. */
    static final Comparator<MemoryRecord> ORDER = (a, b) -> compare(a.capturedAt(), a.id(), b.capturedAt(), b.id());

    /**
     * The in-process form of the store's keyset query: up to {@code limit} memories strictly after the position, in
     * feed order. Memories without a capture time have no place in the feed order and are left out.
     */
    static List<MemoryRecord> batch(Collection<MemoryRecord> all, Instant afterCapturedAt, String afterId, int limit) {
        MemoryFeedCursor after = afterCapturedAt == null || afterId == null
                ? null
                : new MemoryFeedCursor(afterCapturedAt, afterId);
        return all.stream()
                .filter(memory -> memory.capturedAt() != null)
                .filter(memory -> after == null || after.precedes(memory))
                .sorted(ORDER)
                .limit(limit)
                .toList();
    }

    static MemoryFeedCursor of(MemoryRecord memory) {
        return new MemoryFeedCursor(memory.capturedAt(), memory.id());
    }

    /** Negative when the first entry comes earlier in the feed than the second. */
    static int compare(Instant firstAt, String firstId, Instant secondAt, String secondId) {
        int byTime = secondAt.compareTo(firstAt);
        return byTime != 0 ? byTime : secondId.compareTo(firstId);
    }

    /** True when {@code memory} comes after this cursor in feed order, i.e. on a later page. */
    boolean precedes(MemoryRecord memory) {
        return compare(capturedAt, id, memory.capturedAt(), memory.id()) < 0;
    }

    String encode() {
        String raw = VERSION + "|" + capturedAt + "|" + id;
        return Base64.getUrlEncoder().withoutPadding().encodeToString(raw.getBytes(StandardCharsets.UTF_8));
    }

    /** Null or blank means the first page. Anything else that is not a cursor this service issued is a 400. */
    static MemoryFeedCursor parse(String encoded) {
        if (encoded == null || encoded.isBlank()) {
            return null;
        }
        if (encoded.length() > MAX_ENCODED_LENGTH) {
            throw invalid();
        }
        try {
            String raw = new String(Base64.getUrlDecoder().decode(encoded.trim()), StandardCharsets.UTF_8);
            String[] parts = raw.split("\\|", 3);
            if (parts.length != 3 || !VERSION.equals(parts[0]) || parts[2].isEmpty()) {
                throw invalid();
            }
            return new MemoryFeedCursor(Instant.parse(parts[1]), parts[2]);
        } catch (IllegalArgumentException | DateTimeParseException e) {
            throw invalid();
        }
    }

    private static BadRequestException invalid() {
        return new BadRequestException("cursor is not valid");
    }
}
