package com.relay.backend.auth;

import com.relay.backend.common.BadRequestException;
import com.relay.backend.common.ConflictException;
import com.relay.backend.common.ForbiddenException;
import com.relay.backend.common.UnauthorizedException;
import com.relay.backend.user.User;
import com.relay.backend.user.UserProfileResponse;
import com.relay.backend.user.UserRepository;
import com.relay.backend.user.UserRole;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {

    private static final String TEST_SECRET = "dGVzdC1qd3Qtc2VjcmV0LWtleS1mb3ItdW5pdC10ZXN0cy0yNTYtYml0cw==";

    @Mock
    private UserRepository userRepository;

    @Mock
    private RefreshTokenRepository refreshTokenRepository;

    private PasswordEncoder passwordEncoder;
    private JwtService jwtService;
    private AuthService authService;

    @BeforeEach
    void setUp() {
        passwordEncoder = new BCryptPasswordEncoder(4);
        jwtService = new JwtService(TEST_SECRET, 900_000L);
        authService = new AuthService(
                userRepository,
                refreshTokenRepository,
                passwordEncoder,
                jwtService,
                604_800_000L
        );
    }

    @Test
    void signupHashesPasswordAndNormalizesVehiclePlate() {
        when(userRepository.existsByUsernameIgnoreCase("arjun_driver")).thenReturn(false);
        when(userRepository.existsByEmailIgnoreCase("arjun@relay.dev")).thenReturn(false);
        when(userRepository.save(any(User.class))).thenAnswer(inv -> {
            User u = inv.getArgument(0);
            ReflectionTestUtils.setField(u, "id", UUID.randomUUID());
            return u;
        });

        UserProfileResponse response = authService.signup(new SignupRequest(
                "arjun_driver",
                "ARJUN@RELAY.DEV",
                "9876543210",
                "StrongPass123",
                UserRole.DRIVER,
                "DRV-01",
                "tn39ab1234",
                null
        ));

        assertThat(response.username()).isEqualTo("arjun_driver");
        assertThat(response.email()).isEqualTo("arjun@relay.dev");
        assertThat(response.vehiclePlate()).isEqualTo("TN39AB1234");

        ArgumentCaptor<User> captor = ArgumentCaptor.forClass(User.class);
        verify(userRepository).save(captor.capture());
        assertThat(captor.getValue().getPasswordHash()).isNotEqualTo("StrongPass123");
        assertThat(passwordEncoder.matches("StrongPass123", captor.getValue().getPasswordHash())).isTrue();
    }

    @Test
    void signupRejectsDriverWithoutVehiclePlateAndAdminWithoutPin() {
        when(userRepository.existsByUsernameIgnoreCase(any())).thenReturn(false);
        when(userRepository.existsByEmailIgnoreCase(any())).thenReturn(false);

        assertThatThrownBy(() -> authService.signup(new SignupRequest(
                "driver1", "d@relay.dev", "9999999999", "StrongPass123",
                UserRole.DRIVER, null, "  ", null
        ))).isInstanceOf(BadRequestException.class);

        assertThatThrownBy(() -> authService.signup(new SignupRequest(
                "admin1", "a@relay.dev", "9999999999", "StrongPass123",
                UserRole.ADMIN, null, null, null
        ))).isInstanceOf(BadRequestException.class);
    }

    @Test
    void signupRejectsDuplicateUsername() {
        when(userRepository.existsByUsernameIgnoreCase("taken")).thenReturn(true);

        assertThatThrownBy(() -> authService.signup(new SignupRequest(
                "taken", "t@relay.dev", "9999999999", "StrongPass123",
                UserRole.MANAGER, null, null, null
        ))).isInstanceOf(ConflictException.class);
    }

    @Test
    void loginLocksAccountAfterFiveFailedAttempts() {
        User user = new User(
                "mgr", "mgr@relay.dev", "9999999999",
                passwordEncoder.encode("CorrectPass1"), UserRole.MANAGER,
                null, null, null
        );
        ReflectionTestUtils.setField(user, "id", UUID.randomUUID());
        user.setFailedLoginAttempts(4);

        when(userRepository.findByUsernameIgnoreCase("mgr")).thenReturn(Optional.of(user));

        assertThatThrownBy(() -> authService.login(new LoginRequest("mgr", "WrongPass", null, null)))
                .isInstanceOf(UnauthorizedException.class);

        assertThat(user.getFailedLoginAttempts()).isEqualTo(5);
        assertThat(user.getLockedUntil()).isAfter(Instant.now());

        assertThatThrownBy(() -> authService.login(new LoginRequest("mgr", "CorrectPass1", null, null)))
                .isInstanceOf(UnauthorizedException.class)
                .hasMessageContaining("locked");
    }

    @Test
    void loginEnforcesAdminPinAndExpectedRole() {
        User admin = new User(
                "boss", "boss@relay.dev", "9999999999",
                passwordEncoder.encode("CorrectPass1"), UserRole.ADMIN,
                null, null, passwordEncoder.encode("4321")
        );
        ReflectionTestUtils.setField(admin, "id", UUID.randomUUID());

        when(userRepository.findByUsernameIgnoreCase("boss")).thenReturn(Optional.of(admin));

        assertThatThrownBy(() -> authService.login(new LoginRequest("boss", "CorrectPass1", UserRole.MANAGER, "4321")))
                .isInstanceOf(ForbiddenException.class);

        assertThatThrownBy(() -> authService.login(new LoginRequest("boss", "CorrectPass1", UserRole.ADMIN, "0000")))
                .isInstanceOf(UnauthorizedException.class)
                .hasMessageContaining("Admin PIN");

        when(refreshTokenRepository.save(any(RefreshToken.class))).thenAnswer(inv -> inv.getArgument(0));
        AuthTokenResponse tokens = authService.login(new LoginRequest("boss", "CorrectPass1", UserRole.ADMIN, "4321"));
        assertThat(tokens.accessToken()).isNotBlank();
        assertThat(tokens.refreshToken()).isNotBlank();
        assertThat(tokens.user().role()).isEqualTo(UserRole.ADMIN);
    }

    @Test
    void refreshRevokesEntireFamilyOnTokenReuse() {
        User user = new User(
                "mgr", "mgr@relay.dev", "9999999999",
                passwordEncoder.encode("CorrectPass1"), UserRole.MANAGER,
                null, null, null
        );
        ReflectionTestUtils.setField(user, "id", UUID.randomUUID());

        UUID family = UUID.randomUUID();
        RefreshToken reused = new RefreshToken(user, TokenHasher.sha256Hex("old-token"), family, Instant.now().plusSeconds(3600));
        reused.setRevokedAt(Instant.now().minusSeconds(60));

        when(refreshTokenRepository.findByTokenHash(TokenHasher.sha256Hex("old-token")))
                .thenReturn(Optional.of(reused));

        assertThatThrownBy(() -> authService.refresh(new RefreshRequest("old-token")))
                .isInstanceOf(UnauthorizedException.class)
                .hasMessageContaining("reuse");

        verify(refreshTokenRepository).revokeFamily(eq(family), any(Instant.class));
    }
}
