package com.relay.backend.analytics;

import com.relay.backend.common.BadRequestException;
import com.relay.backend.common.ResourceNotFoundException;
import com.relay.backend.route.Checkpoint;
import com.relay.backend.route.CheckpointRepository;
import com.relay.backend.route.VehicleRoute;
import com.relay.backend.route.VehicleRouteRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

@Service
public class AnalyticsService {

    private final VehicleRouteRepository routeRepo;
    private final CheckpointRepository cpRepo;

    public AnalyticsService(VehicleRouteRepository routeRepo, CheckpointRepository cpRepo) {
        this.routeRepo = routeRepo;
        this.cpRepo = cpRepo;
    }

    @Transactional(readOnly = true)
    public RouteAnalyticsResponse getRouteAnalytics(UUID routeId) {
        VehicleRoute route = routeRepo.findByIdWithCheckpoints(routeId)
                .orElseThrow(() -> new ResourceNotFoundException("Route not found."));
        return computeAnalytics(route);
    }

    @Transactional(readOnly = true)
    public RouteAnalyticsResponse searchRouteAnalytics(String query) {
        if (query == null || query.isBlank()) {
            throw new BadRequestException("Search query is required.");
        }

        String trimmed = query.trim();
        List<VehicleRoute> matches = routeRepo.findAllByVehiclePlateOrDriverNumberWithCheckpoints(trimmed);
        if (matches.isEmpty()) {
            throw new ResourceNotFoundException("No route found matching \"" + trimmed + "\".");
        }
        return computeAnalytics(matches.getFirst());
    }

    @Transactional(readOnly = true)
    public FleetAnalyticsSummaryResponse getFleetSummary() {
        return new FleetAnalyticsSummaryResponse(
                routeRepo.count(),
                cpRepo.count(),
                cpRepo.countByIsReachedTrue(),
                cpRepo.countByIsDelayedTrue()
        );
    }

    RouteAnalyticsResponse computeAnalytics(VehicleRoute route) {
        List<Checkpoint> checkpoints = route.getCheckpoints();

        int overallReachedMinutes = checkpoints.stream()
                .filter(cp -> cp.getReachedTime() != null)
                .mapToInt(cp -> toMinutes(cp.getReachedTime()))
                .sum();

        int overallEstimatedMinutes = toMinutes(route.getFinalEstimatedTime());
        int totalDelayMinutes = overallReachedMinutes - overallEstimatedMinutes;
        String totalDelayFormatted = formatMinutesToHHmm(totalDelayMinutes);

        int reachedCount = (int) checkpoints.stream().filter(Checkpoint::isReached).count();
        int delayedCount = (int) checkpoints.stream().filter(Checkpoint::isDelayed).count();

        List<DelayReasonItem> delayReasons = checkpoints.stream()
                .filter(cp -> cp.getDelayReason() != null && !cp.getDelayReason().isBlank())
                .map(cp -> new DelayReasonItem(
                        cp.getId(),
                        cp.getSequenceOrder(),
                        cp.getPlaceName(),
                        cp.getEstimatedTime(),
                        cp.getReachedTime(),
                        cp.isDelayed(),
                        cp.getDelayReason().trim()
                ))
                .toList();

        return new RouteAnalyticsResponse(
                route.getId(),
                route.getVehiclePlate(),
                route.getDriverNumber(),
                route.getFinalEstimatedTime(),
                overallReachedMinutes,
                overallEstimatedMinutes,
                totalDelayMinutes,
                totalDelayFormatted,
                checkpoints.size(),
                reachedCount,
                delayedCount,
                delayReasons
        );
    }

    static int toMinutes(LocalTime time) {
        return time.getHour() * 60 + time.getMinute();
    }

    static String formatMinutesToHHmm(int totalMinutes) {
        boolean isNegative = totalMinutes < 0;
        int absMinutes = Math.abs(totalMinutes);
        int hours = absMinutes / 60;
        int minutes = absMinutes % 60;
        return String.format("%s%02d:%02d", isNegative ? "-" : "", hours, minutes);
    }
}
