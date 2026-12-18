package tech.kayys.jezaku.memory;

/** Looks a media item up in the media service. Null when the media service does not know it. */
interface RemoteMemoryMedia {
    MemoryMediaReference lookup(String mediaId);
}
