package com.relay.backend.analytics;

import com.fasterxml.jackson.annotation.JsonFormat;

import java.time.LocalTime;
import java.util.UUID;

public record DelayReasonItem(
        UUID checkpointId,
        int sequenceOrder,
        String placeName,
        @JsonFormat(pattern = "HH:mm")
        LocalTime estimatedTime,
        @JsonFormat(pattern = "HH:mm")
        LocalTime reachedTime,
        boolean isDelayed,
        String delayReason
) {
}
