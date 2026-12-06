package com.relay.backend.auth;

import com.relay.backend.common.BadRequestException;
import com.relay.backend.common.ConflictException;
import com.relay.backend.common.ForbiddenException;
import com.relay.backend.common.UnauthorizedException;
import com.relay.backend.user.User;
import com.relay.backend.user.UserProfileResponse;
import com.relay.backend.user.UserRepository;
import com.relay.backend.user.UserRole;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Locale;
import java.util.UUID;

@Service
public class AuthService {

    private static final Logger log = LoggerFactory.getLogger(AuthService.class);
    private static final int MAX_FAILED_ATTEMPTS = 5;
    private static final long LOCK_MINUTES = 15L;

    private final UserRepository userRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final long refreshExpirationMs;

    public AuthService(
            UserRepository userRepository,
            RefreshTokenRepository refreshTokenRepository,
            PasswordEncoder passwordEncoder,
            JwtService jwtService,
            @Value("${app.jwt.refresh-expiration-ms}") long refreshExpirationMs
    ) {
        this.userRepository = userRepository;
        this.refreshTokenRepository = refreshTokenRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.refreshExpirationMs = refreshExpirationMs;
    }

    @Transactional
    public UserProfileResponse signup(SignupRequest request) {
        String normalizedUsername = request.username().trim();
        String normalizedEmail = request.email().trim().toLowerCase(Locale.ROOT);

        if (userRepository.existsByUsernameIgnoreCase(normalizedUsername)) {
            throw new ConflictException("Username '" + normalizedUsername + "' is already registered.");
        }
        if (userRepository.existsByEmailIgnoreCase(normalizedEmail)) {
            throw new ConflictException("Email '" + normalizedEmail + "' is already registered.");
        }

        String vehiclePlate = trimToNull(request.vehiclePlate());
        if (request.role() == UserRole.DRIVER && vehiclePlate == null) {
            throw new BadRequestException("Vehicle plate is required for driver accounts.");
        }

        String adminPinHash = null;
        if (request.role() == UserRole.ADMIN) {
            String rawPin = trimToNull(request.adminPin());
            if (rawPin == null) {
                throw new BadRequestException("Admin PIN is required for admin accounts.");
            }
            adminPinHash = passwordEncoder.encode(rawPin);
        }

        User user = userRepository.save(new User(
                normalizedUsername,
                normalizedEmail,
                request.phone().trim(),
                passwordEncoder.encode(request.password()),
                request.role(),
                trimToNull(request.driverId()),
                vehiclePlate != null ? vehiclePlate.toUpperCase(Locale.ROOT) : null,
                adminPinHash
        ));

        log.info("Registered user id={} role={}", user.getId(), user.getRole());
        return UserProfileResponse.from(user);
    }

    @Transactional(noRollbackFor = {UnauthorizedException.class, ForbiddenException.class})
    public AuthTokenResponse login(LoginRequest request) {
        String username = request.username().trim();
        User user = userRepository.findByUsernameIgnoreCase(username)
                .orElseThrow(() -> new UnauthorizedException("Invalid username or password."));

        Instant now = Instant.now();
        if (user.getLockedUntil() != null && user.getLockedUntil().isAfter(now)) {
            throw new UnauthorizedException("Account is temporarily locked due to repeated failed attempts. Try again later.");
        }

        if (!passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            recordFailedAttempt(user, now);
            throw new UnauthorizedException("Invalid username or password.");
        }

        if (request.expectedRole() != null && user.getRole() != request.expectedRole()) {
            throw new ForbiddenException("Account belongs to " + user.getRole() + ", not " + request.expectedRole() + ".");
        }

        if (user.getRole() == UserRole.ADMIN) {
            String rawPin = trimToNull(request.adminPin());
            if (rawPin == null || user.getAdminPinHash() == null || !passwordEncoder.matches(rawPin, user.getAdminPinHash())) {
                recordFailedAttempt(user, now);
                throw new UnauthorizedException("Invalid Admin PIN.");
            }
        }

        if (user.getFailedLoginAttempts() > 0 || user.getLockedUntil() != null) {
            user.setFailedLoginAttempts(0);
            user.setLockedUntil(null);
            userRepository.save(user);
        }

        return issueTokenPair(user, UUID.randomUUID(), now);
    }

    @Transactional(noRollbackFor = UnauthorizedException.class)
    public AuthTokenResponse refresh(RefreshRequest request) {
        String tokenHash = TokenHasher.sha256Hex(request.refreshToken().trim());
        RefreshToken existing = refreshTokenRepository.findByTokenHash(tokenHash)
                .orElseThrow(() -> new UnauthorizedException("Invalid refresh token."));

        Instant now = Instant.now();
        if (existing.getRevokedAt() != null || existing.getReplacedById() != null) {
            refreshTokenRepository.revokeFamily(existing.getTokenFamily(), now);
            log.warn("Refresh token reuse detected for userId={} family={}", existing.getUser().getId(), existing.getTokenFamily());
            throw new UnauthorizedException("Refresh token reuse detected. Session has been revoked.");
        }

        if (existing.getExpiresAt().isBefore(now)) {
            existing.setRevokedAt(now);
            refreshTokenRepository.save(existing);
            throw new UnauthorizedException("Refresh token has expired.");
        }

        User user = existing.getUser();
        AuthTokenResponse response = issueTokenPair(user, existing.getTokenFamily(), now);

        String newHash = TokenHasher.sha256Hex(response.refreshToken());
        RefreshToken rotated = refreshTokenRepository.findByTokenHash(newHash).orElseThrow();
        existing.setRevokedAt(now);
        existing.setReplacedById(rotated.getId());
        refreshTokenRepository.save(existing);

        return response;
    }

    @Transactional
    public void logout(UUID userId, String rawRefreshToken) {
        Instant now = Instant.now();
        if (rawRefreshToken != null && !rawRefreshToken.isBlank()) {
            String hash = TokenHasher.sha256Hex(rawRefreshToken.trim());
            refreshTokenRepository.findByTokenHash(hash).ifPresent(rt -> {
                if (rt.getUser().getId().equals(userId)) {
                    refreshTokenRepository.revokeFamily(rt.getTokenFamily(), now);
                }
            });
            return;
        }
        refreshTokenRepository.revokeAllForUser(userId, now);
    }

    private AuthTokenResponse issueTokenPair(User user, UUID tokenFamily, Instant now) {
        String accessToken = jwtService.generateAccessToken(
                user.getId(),
                user.getUsername(),
                user.getRole(),
                user.getVehiclePlate()
        );
        String rawRefreshToken = TokenHasher.generateOpaqueToken();
        String refreshHash = TokenHasher.sha256Hex(rawRefreshToken);

        refreshTokenRepository.save(new RefreshToken(
                user,
                refreshHash,
                tokenFamily,
                now.plusMillis(refreshExpirationMs)
        ));

        return new AuthTokenResponse(
                accessToken,
                rawRefreshToken,
                "Bearer",
                jwtService.getAccessExpirationSeconds(),
                UserProfileResponse.from(user)
        );
    }

    private void recordFailedAttempt(User user, Instant now) {
        int nextAttempts = user.getFailedLoginAttempts() + 1;
        user.setFailedLoginAttempts(nextAttempts);
        if (nextAttempts >= MAX_FAILED_ATTEMPTS) {
            user.setLockedUntil(now.plus(LOCK_MINUTES, ChronoUnit.MINUTES));
            log.warn("Locked account userId={} after {} failed attempts", user.getId(), nextAttempts);
        }
        userRepository.save(user);
    }

    private String trimToNull(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }
}
