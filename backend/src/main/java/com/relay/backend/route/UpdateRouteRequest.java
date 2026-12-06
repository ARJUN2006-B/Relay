package com.relay.backend.route;

import com.fasterxml.jackson.annotation.JsonFormat;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.LocalTime;

public record UpdateRouteRequest(
        @NotBlank(message = "Vehicle plate is required")
        @Size(max = 50, message = "Vehicle plate must not exceed 50 characters")
        String vehiclePlate,

        @Size(max = 100, message = "Driver number must not exceed 100 characters")
        String driverNumber,

        @NotNull(message = "Final estimated time is required")
        @JsonFormat(pattern = "HH:mm")
        LocalTime finalEstimatedTime
) {
}
