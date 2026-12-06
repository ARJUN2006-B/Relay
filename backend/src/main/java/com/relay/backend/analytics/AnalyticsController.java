package com.relay.backend.analytics;

import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/analytics")
@PreAuthorize("hasAnyRole('MANAGER', 'ADMIN')")
public class AnalyticsController {

    private final AnalyticsService analyticsService;

    public AnalyticsController(AnalyticsService analyticsService) {
        this.analyticsService = analyticsService;
    }

    @GetMapping("/routes/{routeId}")
    public ResponseEntity<RouteAnalyticsResponse> getRouteAnalytics(@PathVariable UUID routeId) {
        return ResponseEntity.ok(analyticsService.getRouteAnalytics(routeId));
    }

    @GetMapping("/search")
    public ResponseEntity<RouteAnalyticsResponse> searchRouteAnalytics(@RequestParam String query) {
        return ResponseEntity.ok(analyticsService.searchRouteAnalytics(query));
    }

    @GetMapping("/summary")
    public ResponseEntity<FleetAnalyticsSummaryResponse> getFleetSummary() {
        return ResponseEntity.ok(analyticsService.getFleetSummary());
    }
}
