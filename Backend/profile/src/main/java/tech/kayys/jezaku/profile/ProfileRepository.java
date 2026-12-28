package tech.kayys.jezaku.profile;

import java.util.List;

interface ProfileRepository {
    void save(ProfileRecord profile);

    ProfileRecord findById(String userId);

    /**
     * Profiles that allow nearby discovery and whose display name, handle or one interest contains
     * {@code lowercaseQuery} (compared case-insensitively), ordered by display name.
     */
    List<ProfileRecord> searchDiscoverable(String lowercaseQuery);
}
