package com.relay.backend.route;

import com.relay.backend.analytics.AnalyticsController;
import com.relay.backend.analytics.AnalyticsService;
import com.relay.backend.analytics.FleetAnalyticsSummaryResponse;
import com.relay.backend.auth.JwtAuthenticationFilter;
import com.relay.backend.auth.JwtService;
import com.relay.backend.auth.SecurityConfig;
import com.relay.backend.common.GlobalExceptionHandler;
import com.relay.backend.common.RequestCorrelationFilter;
import com.relay.backend.user.UserRole;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = {VehicleRouteController.class, AnalyticsController.class})
@Import({
        SecurityConfig.class,
        JwtService.class,
        JwtAuthenticationFilter.class,
        RequestCorrelationFilter.class,
        GlobalExceptionHandler.class
})
@ActiveProfiles("test")
@TestPropertySource(properties = {
        "app.jwt.secret=dGVzdC1qd3Qtc2VjcmV0LWtleS1mb3ItdW5pdC10ZXN0cy0yNTYtYml0cw==",
        "app.jwt.access-expiration-ms=900000",
        "app.jwt.refresh-expiration-ms=604800000",
        "app.cors.allowed-origins=http://localhost:5173"
})
class RouteAndAnalyticsControllerSecurityTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private JwtService jwtService;

    @MockitoBean
    private VehicleRouteService routeService;

    @MockitoBean
    private AnalyticsService analyticsService;

    @Test
    void driverCannotCreateRoutesOrViewAnalyticsSummary() throws Exception {
        String driverToken = jwtService.generateAccessToken(
                UUID.randomUUID(), "driver1", UserRole.DRIVER, "TN39AB1234"
        );

        mockMvc.perform(post("/api/v1/routes")
                        .header("Authorization", "Bearer " + driverToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "vehiclePlate": "TN39AB1234",
                                  "driverNumber": "DRV-1",
                                  "finalEstimatedTime": "18:00",
                                  "checkpoints": [
                                    {"placeName": "Salem", "estimatedTime": "10:00"}
                                  ]
                                }
                                """))
                .andExpect(status().isForbidden());

        mockMvc.perform(get("/api/v1/analytics/summary")
                        .header("Authorization", "Bearer " + driverToken))
                .andExpect(status().isForbidden());
    }

    @Test
    void driverCanFetchMyRouteAndUpdateCheckpointTracking() throws Exception {
        UUID routeId = UUID.randomUUID();
        UUID cpId = UUID.randomUUID();
        String driverToken = jwtService.generateAccessToken(
                UUID.randomUUID(), "driver1", UserRole.DRIVER, "TN39AB1234"
        );

        RouteResponse routeResponse = new RouteResponse(
                routeId,
                "TN39AB1234",
                "DRV-1",
                LocalTime.of(18, 0),
                List.of(new CheckpointResponse(cpId, 0, "Salem", LocalTime.of(10, 0), null, false, false, null)),
                Instant.now(),
                Instant.now()
        );
        when(routeService.findMyRoute(any())).thenReturn(routeResponse);

        mockMvc.perform(get("/api/v1/routes/my-route")
                        .header("Authorization", "Bearer " + driverToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.vehiclePlate").value("TN39AB1234"));

        CheckpointResponse updatedCp = new CheckpointResponse(
                cpId, 0, "Salem", LocalTime.of(10, 0), LocalTime.of(10, 20), true, true, "Rain"
        );
        when(routeService.updateTracking(eq(routeId), eq(cpId), any(), any())).thenReturn(updatedCp);

        mockMvc.perform(patch("/api/v1/routes/{routeId}/checkpoints/{cpId}/tracking", routeId, cpId)
                        .header("Authorization", "Bearer " + driverToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "isReached": true,
                                  "reachedTime": "10:20",
                                  "isDelayed": true,
                                  "delayReason": "Rain"
                                }
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.isReached").value(true))
                .andExpect(jsonPath("$.delayReason").value("Rain"));
    }

    @Test
    void managerCanCreateRouteAndViewFleetAnalyticsSummary() throws Exception {
        UUID managerId = UUID.randomUUID();
        UUID routeId = UUID.randomUUID();
        String managerToken = jwtService.generateAccessToken(
                managerId, "manager1", UserRole.MANAGER, null
        );

        RouteResponse created = new RouteResponse(
                routeId,
                "TN39AB1234",
                "DRV-1",
                LocalTime.of(18, 0),
                List.of(new CheckpointResponse(UUID.randomUUID(), 0, "Salem", LocalTime.of(10, 0), null, false, false, null)),
                Instant.now(),
                Instant.now()
        );
        when(routeService.create(eq(managerId), any())).thenReturn(created);
        when(analyticsService.getFleetSummary()).thenReturn(new FleetAnalyticsSummaryResponse(3, 12, 8, 2));

        mockMvc.perform(post("/api/v1/routes")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "vehiclePlate": "TN39AB1234",
                                  "driverNumber": "DRV-1",
                                  "finalEstimatedTime": "18:00",
                                  "checkpoints": [
                                    {"placeName": "Salem", "estimatedTime": "10:00"}
                                  ]
                                }
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.vehiclePlate").value("TN39AB1234"));

        mockMvc.perform(get("/api/v1/analytics/summary")
                        .header("Authorization", "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalRoutes").value(3))
                .andExpect(jsonPath("$.delayedCheckpoints").value(2));
    }
}
