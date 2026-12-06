package com.relay.backend.user;

import java.time.Instant;
import java.util.UUID;

public record UserProfileResponse(
        UUID id,
        String username,
        String email,
        String phone,
        UserRole role,
        String driverId,
        String vehiclePlate,
        Instant createdAt,
        Instant updatedAt
) {

    public static UserProfileResponse from(User user) {
        return new UserProfileResponse(
                user.getId(),
                user.getUsername(),
                user.getEmail(),
                user.getPhone(),
                user.getRole(),
                user.getDriverId(),
                user.getVehiclePlate(),
                user.getCreatedAt(),
                user.getUpdatedAt()
        );
    }
}
