package tech.kayys.jezaku.memory;

import tech.kayys.jezaku.memory.MemoryDtos.MemoryResponse;

import java.util.List;

/**
 * One page of the global feed. {@code nextCursor} is null when no candidates remain; a page can hold fewer
 * entries than the limit (even none) while a cursor is still present, so clients page on the cursor.
 */
public record MemoryFeedPage(List<MemoryResponse> items, String nextCursor) {
}
