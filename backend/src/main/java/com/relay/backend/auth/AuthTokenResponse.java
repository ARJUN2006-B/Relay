package com.relay.backend.auth;

import com.relay.backend.user.UserProfileResponse;

public record AuthTokenResponse(
        String accessToken,
        String refreshToken,
        String tokenType,
        long expiresInSeconds,
        UserProfileResponse user
) {
}
