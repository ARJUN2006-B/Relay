package com.relay.backend.user;

import com.relay.backend.common.BadRequestException;
import com.relay.backend.common.ConflictException;
import com.relay.backend.common.ResourceNotFoundException;
import com.relay.backend.common.UnauthorizedException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Locale;
import java.util.UUID;

@Service
public class UserService {

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;

    public UserService(UserRepository userRepository, PasswordEncoder passwordEncoder) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
    }

    @Transactional(readOnly = true)
    public UserProfileResponse getProfile(UUID userId) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ResourceNotFoundException("User not found."));
        return UserProfileResponse.from(user);
    }

    @Transactional
    public UserProfileResponse updateProfile(UUID userId, UpdateProfileRequest request) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ResourceNotFoundException("User not found."));

        String nextUsername = request.username().trim();
        String nextEmail = request.email().trim().toLowerCase(Locale.ROOT);
        String nextPhone = request.phone().trim();

        if (userRepository.existsByUsernameIgnoreCaseAndIdNot(nextUsername, userId)) {
            throw new ConflictException("Username '" + nextUsername + "' is already taken.");
        }
        if (userRepository.existsByEmailIgnoreCaseAndIdNot(nextEmail, userId)) {
            throw new ConflictException("Email '" + nextEmail + "' is already in use.");
        }

        if (request.newPassword() != null && !request.newPassword().isBlank()) {
            if (request.currentPassword() == null || request.currentPassword().isBlank()) {
                throw new BadRequestException("Current password is required to set a new password.");
            }
            if (!passwordEncoder.matches(request.currentPassword(), user.getPasswordHash())) {
                throw new UnauthorizedException("Current password is incorrect.");
            }
            user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        }

        user.setUsername(nextUsername);
        user.setEmail(nextEmail);
        user.setPhone(nextPhone);

        User saved = userRepository.save(user);
        return UserProfileResponse.from(saved);
    }
}
