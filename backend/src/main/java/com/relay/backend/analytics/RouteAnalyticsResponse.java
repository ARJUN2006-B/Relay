package com.relay.backend.analytics;

import com.fasterxml.jackson.annotation.JsonFormat;

import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

public record RouteAnalyticsResponse(
        UUID routeId,
        String vehiclePlate,
        String driverNumber,
        @JsonFormat(pattern = "HH:mm")
        LocalTime finalEstimatedTime,
        int overallReachedMinutes,
        int overallEstimatedMinutes,
        int totalDelayMinutes,
        String totalDelayFormatted,
        int totalCheckpoints,
        int reachedCheckpoints,
        int delayedCheckpoints,
        List<DelayReasonItem> delayReasons
) {
}
