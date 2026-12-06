package com.relay.backend.analytics;

import com.relay.backend.common.BadRequestException;
import com.relay.backend.common.ResourceNotFoundException;
import com.relay.backend.route.Checkpoint;
import com.relay.backend.route.CheckpointRepository;
import com.relay.backend.route.VehicleRoute;
import com.relay.backend.route.VehicleRouteRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AnalyticsServiceTest {

    @Mock
    private VehicleRouteRepository routeRepo;

    @Mock
    private CheckpointRepository cpRepo;

    private AnalyticsService analyticsService;

    @BeforeEach
    void setUp() {
        analyticsService = new AnalyticsService(routeRepo, cpRepo);
    }

    @Test
    void searchRouteAnalyticsComputes24HourDelayTotalsAndDelayReasons() {
        VehicleRoute route = new VehicleRoute("TN39AB1234", "DRV-01", LocalTime.of(10, 0), null);
        ReflectionTestUtils.setField(route, "id", UUID.randomUUID());

        Checkpoint cp1 = new Checkpoint(0, "Salem", LocalTime.of(5, 0));
        ReflectionTestUtils.setField(cp1, "id", UUID.randomUUID());
        cp1.setReached(true);
        cp1.setReachedTime(LocalTime.of(5, 30)); // 330 min
        cp1.setDelayed(true);
        cp1.setDelayReason("Highway congestion");

        Checkpoint cp2 = new Checkpoint(1, "Erode", LocalTime.of(7, 0));
        ReflectionTestUtils.setField(cp2, "id", UUID.randomUUID());
        cp2.setReached(true);
        cp2.setReachedTime(LocalTime.of(6, 0)); // 360 min

        route.addCheckpoint(cp1);
        route.addCheckpoint(cp2);

        when(routeRepo.findAllByVehiclePlateOrDriverNumberWithCheckpoints("tn39ab1234"))
                .thenReturn(List.of(route));

        RouteAnalyticsResponse analytics = analyticsService.searchRouteAnalytics(" tn39ab1234 ");

        assertThat(analytics.overallReachedMinutes()).isEqualTo(690);
        assertThat(analytics.overallEstimatedMinutes()).isEqualTo(600);
        assertThat(analytics.totalDelayMinutes()).isEqualTo(90);
        assertThat(analytics.totalDelayFormatted()).isEqualTo("01:30");
        assertThat(analytics.totalCheckpoints()).isEqualTo(2);
        assertThat(analytics.reachedCheckpoints()).isEqualTo(2);
        assertThat(analytics.delayedCheckpoints()).isEqualTo(1);
        assertThat(analytics.delayReasons()).hasSize(1);
        assertThat(analytics.delayReasons().getFirst().delayReason()).isEqualTo("Highway congestion");
    }

    @Test
    void formatMinutesPreservesNegativeSign() {
        assertThat(AnalyticsService.formatMinutesToHHmm(-15)).isEqualTo("-00:15");
        assertThat(AnalyticsService.formatMinutesToHHmm(0)).isEqualTo("00:00");
        assertThat(AnalyticsService.formatMinutesToHHmm(125)).isEqualTo("02:05");
    }

    @Test
    void searchRouteAnalyticsRejectsBlankQueryAndThrowsNotFoundWhenNoMatch() {
        assertThatThrownBy(() -> analyticsService.searchRouteAnalytics("   "))
                .isInstanceOf(BadRequestException.class);

        when(routeRepo.findAllByVehiclePlateOrDriverNumberWithCheckpoints("UNKNOWN"))
                .thenReturn(List.of());

        assertThatThrownBy(() -> analyticsService.searchRouteAnalytics("UNKNOWN"))
                .isInstanceOf(ResourceNotFoundException.class);
    }
}
