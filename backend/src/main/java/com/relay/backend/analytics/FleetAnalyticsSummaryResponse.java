package com.relay.backend.analytics;

public record FleetAnalyticsSummaryResponse(
        long totalRoutes,
        long totalCheckpoints,
        long reachedCheckpoints,
        long delayedCheckpoints
) {
}
