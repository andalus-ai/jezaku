-- The global feed pages by (captured_at, id) with a keyset query instead of reading every memory.
-- Bytewise id order ("C" collation) matches String.compareTo, which defines the feed order in the service.
CREATE INDEX memory_feed_order_idx ON memory (captured_at DESC, id COLLATE "C" DESC);
