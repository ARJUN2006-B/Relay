package com.relay.backend.auth;

import com.relay.backend.user.UserRole;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record SignupRequest(
        @NotBlank(message = "Username is required")
        @Size(min = 3, max = 100, message = "Username must be between 3 and 100 characters")
        String username,

        @NotBlank(message = "Email is required")
        @Email(message = "Email must be valid")
        @Size(max = 255, message = "Email must not exceed 255 characters")
        String email,

        @NotBlank(message = "Phone number is required")
        @Size(max = 30, message = "Phone number must not exceed 30 characters")
        String phone,

        @NotBlank(message = "Password is required")
        @Size(min = 8, max = 100, message = "Password must be between 8 and 100 characters")
        String password,

        @NotNull(message = "Role is required")
        UserRole role,

        @Size(max = 100, message = "Driver ID must not exceed 100 characters")
        String driverId,

        @Size(max = 50, message = "Vehicle plate must not exceed 50 characters")
        String vehiclePlate,

        @Size(min = 4, max = 20, message = "Admin PIN must be between 4 and 20 characters")
        String adminPin
) {
}
