package com.relay.backend.route;

import com.fasterxml.jackson.annotation.JsonFormat;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.LocalTime;
import java.util.List;

public record CreateRouteRequest(
        @NotBlank(message = "Vehicle plate is required")
        @Size(max = 50, message = "Vehicle plate must not exceed 50 characters")
        String vehiclePlate,

        @Size(max = 100, message = "Driver number must not exceed 100 characters")
        String driverNumber,

        @NotNull(message = "Final estimated time is required")
        @JsonFormat(pattern = "HH:mm")
        LocalTime finalEstimatedTime,

        @NotEmpty(message = "At least one checkpoint is required")
        @Size(max = 50, message = "Cannot exceed 50 checkpoints per route")
        @Valid
        List<CreateCheckpointRequest> checkpoints
) {
}
