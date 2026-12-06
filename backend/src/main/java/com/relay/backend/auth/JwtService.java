package com.relay.backend.auth;

import com.relay.backend.user.UserRole;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.io.Decoders;
import io.jsonwebtoken.security.Keys;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.time.Instant;
import java.util.Date;
import java.util.UUID;

@Service
public class JwtService {

    private static final int MIN_KEY_BYTES = 32;

    private final SecretKey signingKey;
    private final long accessExpirationMs;

    public JwtService(
            @Value("${app.jwt.secret}") String base64Secret,
            @Value("${app.jwt.access-expiration-ms}") long accessExpirationMs
    ) {
        if (base64Secret == null || base64Secret.isBlank()) {
            throw new IllegalStateException("JWT_SECRET environment variable (app.jwt.secret) must be configured.");
        }
        byte[] keyBytes = Decoders.BASE64.decode(base64Secret.trim());
        if (keyBytes.length < MIN_KEY_BYTES) {
            throw new IllegalStateException("JWT_SECRET must decode to at least 256 bits (32 bytes).");
        }
        this.signingKey = Keys.hmacShaKeyFor(keyBytes);
        this.accessExpirationMs = accessExpirationMs;
    }

    public String generateAccessToken(UUID userId, String username, UserRole role, String vehiclePlate) {
        Instant now = Instant.now();
        Instant expiry = now.plusMillis(accessExpirationMs);

        var builder = Jwts.builder()
                .subject(userId.toString())
                .claim("username", username)
                .claim("role", role.name())
                .issuedAt(Date.from(now))
                .expiration(Date.from(expiry));

        if (vehiclePlate != null && !vehiclePlate.isBlank()) {
            builder.claim("vehiclePlate", vehiclePlate);
        }

        return builder.signWith(signingKey, Jwts.SIG.HS256).compact();
    }

    public AuthenticatedUser parseAccessToken(String token) {
        Claims claims = Jwts.parser()
                .verifyWith(signingKey)
                .build()
                .parseSignedClaims(token)
                .getPayload();

        UUID userId = UUID.fromString(claims.getSubject());
        String username = claims.get("username", String.class);
        UserRole role = UserRole.valueOf(claims.get("role", String.class));
        String vehiclePlate = claims.get("vehiclePlate", String.class);

        return new AuthenticatedUser(userId, username, role, vehiclePlate);
    }

    public long getAccessExpirationSeconds() {
        return accessExpirationMs / 1000L;
    }
}
