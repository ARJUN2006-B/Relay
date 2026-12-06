package com.relay.backend.route;

import com.fasterxml.jackson.annotation.JsonFormat;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.time.LocalTime;

public record CreateCheckpointRequest(
        @NotBlank(message = "Place name is required")
        @Size(max = 255, message = "Place name must not exceed 255 characters")
        String placeName,

        @JsonFormat(pattern = "HH:mm")
        LocalTime estimatedTime
) {
}
