package tech.kayys.jezaku.profile;

import tech.kayys.jezaku.profile.ProfileDtos.ParentalControls;
import tech.kayys.jezaku.profile.ProfileDtos.PrivacySettings;

import java.time.Instant;
import java.util.List;

/** A stored profile. */
record ProfileRecord(
        String userId,
        String displayName,
        String handle,
        String bio,
        String avatarUrl,
        String ageBand,
        List<String> interests,
        PrivacySettings privacy,
        ParentalControls parentalControls,
        Instant createdAt,
        Instant updatedAt) {
    ProfileRecord withPrivacy(PrivacySettings privacy, Instant updatedAt) {
        return new ProfileRecord(userId, displayName, handle, bio, avatarUrl, ageBand, interests, privacy,
                parentalControls, createdAt, updatedAt);
    }

    ProfileRecord withParentalControls(ParentalControls controls, Instant updatedAt) {
        return new ProfileRecord(userId, displayName, handle, bio, avatarUrl, ageBand, interests, privacy,
                controls, createdAt, updatedAt);
    }
}
