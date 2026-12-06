package com.relay.backend.route;

import com.fasterxml.jackson.annotation.JsonFormat;
import jakarta.validation.constraints.Size;

import java.time.LocalTime;

public record DriverCheckpointUpdateRequest(
        Boolean isReached,

        @JsonFormat(pattern = "HH:mm")
        LocalTime reachedTime,

        Boolean clearReachedTime,

        Boolean isDelayed,

        @Size(max = 1000, message = "Delay reason must not exceed 1000 characters")
        String delayReason
) {
}
