package com.relay.backend.route;

import com.fasterxml.jackson.annotation.JsonFormat;

import java.time.LocalTime;
import java.util.UUID;

public record CheckpointResponse(
        UUID id,
        int sequenceOrder,
        String placeName,
        @JsonFormat(pattern = "HH:mm")
        LocalTime estimatedTime,
        @JsonFormat(pattern = "HH:mm")
        LocalTime reachedTime,
        boolean isReached,
        boolean isDelayed,
        String delayReason
) {

    public static CheckpointResponse from(Checkpoint cp) {
        return new CheckpointResponse(
                cp.getId(),
                cp.getSequenceOrder(),
                cp.getPlaceName(),
                cp.getEstimatedTime(),
                cp.getReachedTime(),
                cp.isReached(),
                cp.isDelayed(),
                cp.getDelayReason()
        );
    }
}
