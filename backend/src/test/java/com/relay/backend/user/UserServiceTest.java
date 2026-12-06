package com.relay.backend.user;

import com.relay.backend.common.BadRequestException;
import com.relay.backend.common.ConflictException;
import com.relay.backend.common.UnauthorizedException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.util.ReflectionTestUtils;

import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class UserServiceTest {

    @Mock
    private UserRepository userRepository;

    private PasswordEncoder passwordEncoder;
    private UserService userService;

    @BeforeEach
    void setUp() {
        passwordEncoder = new BCryptPasswordEncoder(4);
        userService = new UserService(userRepository, passwordEncoder);
    }

    @Test
    void updateProfileMutatesFieldsAndChangesPasswordWhenCurrentMatches() {
        UUID userId = UUID.randomUUID();
        User user = new User(
                "oldname", "old@relay.dev", "1111111111",
                passwordEncoder.encode("OldPass123"), UserRole.MANAGER,
                null, null, null
        );
        ReflectionTestUtils.setField(user, "id", userId);

        when(userRepository.findById(userId)).thenReturn(Optional.of(user));
        when(userRepository.existsByUsernameIgnoreCaseAndIdNot("newname", userId)).thenReturn(false);
        when(userRepository.existsByEmailIgnoreCaseAndIdNot("new@relay.dev", userId)).thenReturn(false);
        when(userRepository.save(any(User.class))).thenAnswer(inv -> inv.getArgument(0));

        UserProfileResponse updated = userService.updateProfile(
                userId,
                new UpdateProfileRequest("newname", "2222222222", "NEW@RELAY.DEV", "OldPass123", "NewPass123")
        );

        assertThat(updated.username()).isEqualTo("newname");
        assertThat(updated.email()).isEqualTo("new@relay.dev");
        assertThat(updated.phone()).isEqualTo("2222222222");
        assertThat(passwordEncoder.matches("NewPass123", user.getPasswordHash())).isTrue();
    }

    @Test
    void updateProfileRejectsDuplicateUsernameAndWrongCurrentPassword() {
        UUID userId = UUID.randomUUID();
        User user = new User(
                "arjun", "arjun@relay.dev", "1111111111",
                passwordEncoder.encode("OldPass123"), UserRole.DRIVER,
                null, "TN39AB1234", null
        );
        ReflectionTestUtils.setField(user, "id", userId);

        when(userRepository.findById(userId)).thenReturn(Optional.of(user));
        when(userRepository.existsByUsernameIgnoreCaseAndIdNot("taken", userId)).thenReturn(true);

        assertThatThrownBy(() -> userService.updateProfile(
                userId,
                new UpdateProfileRequest("taken", "1111111111", "arjun@relay.dev", null, null)
        )).isInstanceOf(ConflictException.class);

        when(userRepository.existsByUsernameIgnoreCaseAndIdNot("arjun", userId)).thenReturn(false);
        when(userRepository.existsByEmailIgnoreCaseAndIdNot("arjun@relay.dev", userId)).thenReturn(false);

        assertThatThrownBy(() -> userService.updateProfile(
                userId,
                new UpdateProfileRequest("arjun", "1111111111", "arjun@relay.dev", null, "NewPass123")
        )).isInstanceOf(BadRequestException.class);

        assertThatThrownBy(() -> userService.updateProfile(
                userId,
                new UpdateProfileRequest("arjun", "1111111111", "arjun@relay.dev", "WrongPass", "NewPass123")
        )).isInstanceOf(UnauthorizedException.class);
    }
}
