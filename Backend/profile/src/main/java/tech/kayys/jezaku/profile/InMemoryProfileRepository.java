package tech.kayys.jezaku.profile;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Typed;

import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@ApplicationScoped
@Typed(InMemoryProfileRepository.class)
public class InMemoryProfileRepository implements ProfileRepository {
    private final Map<String, ProfileRecord> profiles = new ConcurrentHashMap<>();

    @Override
    public void save(ProfileRecord profile) {
        profiles.put(profile.userId(), profile);
    }

    @Override
    public ProfileRecord findById(String userId) {
        return profiles.get(userId);
    }

    @Override
    public List<ProfileRecord> searchDiscoverable(String lowercaseQuery) {
        return profiles.values().stream()
                .filter(profile -> profile.privacy().allowNearbyDiscovery())
                .filter(profile -> matches(profile, lowercaseQuery))
                .sorted(Comparator.comparing(ProfileRecord::displayName).thenComparing(ProfileRecord::userId))
                .toList();
    }

    private static boolean matches(ProfileRecord profile, String query) {
        return profile.displayName().toLowerCase(Locale.ROOT).contains(query)
                || profile.handle().toLowerCase(Locale.ROOT).contains(query)
                || profile.interests().stream().anyMatch(interest -> interest.toLowerCase(Locale.ROOT).contains(query));
    }
}
