package com.relay.backend.route;

import com.relay.backend.auth.AuthenticatedUser;
import com.relay.backend.common.BadRequestException;
import com.relay.backend.common.ForbiddenException;
import com.relay.backend.user.User;
import com.relay.backend.user.UserRepository;
import com.relay.backend.user.UserRole;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.LocalTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class VehicleRouteServiceTest {

    @Mock
    private VehicleRouteRepository routeRepo;

    @Mock
    private CheckpointRepository cpRepo;

    @Mock
    private UserRepository userRepo;

    private VehicleRouteService service;

    @BeforeEach
    void setUp() {
        service = new VehicleRouteService(routeRepo, cpRepo, userRepo);
    }

    @Test
    void createNormalizesPlateAndAssignsSequentialCheckpointOrder() {
        UUID managerId = UUID.randomUUID();
        User manager = new User("mgr", "mgr@relay.dev", "9999999999", "hash", UserRole.MANAGER, null, null, null);
        ReflectionTestUtils.setField(manager, "id", managerId);

        when(userRepo.findById(managerId)).thenReturn(Optional.of(manager));
        when(routeRepo.save(any(VehicleRoute.class))).thenAnswer(inv -> {
            VehicleRoute saved = inv.getArgument(0);
            ReflectionTestUtils.setField(saved, "id", UUID.randomUUID());
            return saved;
        });

        CreateRouteRequest req = new CreateRouteRequest(
                " tn39ab1234 ",
                " DRV-07 ",
                LocalTime.of(18, 30),
                List.of(
                        new CreateCheckpointRequest("Salem", LocalTime.of(10, 0)),
                        new CreateCheckpointRequest("Erode", LocalTime.of(12, 15))
                )
        );

        RouteResponse response = service.create(managerId, req);

        assertThat(response.vehiclePlate()).isEqualTo("TN39AB1234");
        assertThat(response.driverNumber()).isEqualTo("DRV-07");
        assertThat(response.checkpoints()).hasSize(2);
        assertThat(response.checkpoints().get(0).sequenceOrder()).isZero();
        assertThat(response.checkpoints().get(1).sequenceOrder()).isEqualTo(1);
    }

    @Test
    void findMyRouteRejectsDriverWithoutVehiclePlate() {
        AuthenticatedUser driver = new AuthenticatedUser(UUID.randomUUID(), "drv", UserRole.DRIVER, " ");

        assertThatThrownBy(() -> service.findMyRoute(driver))
                .isInstanceOf(BadRequestException.class);
    }

    @Test
    void addCheckpointUsesNextSequenceOrderAfterDeletions() {
        UUID routeId = UUID.randomUUID();
        VehicleRoute route = new VehicleRoute("TN39AB1234", "DRV-1", LocalTime.of(18, 0), null);
        ReflectionTestUtils.setField(route, "id", routeId);

        when(routeRepo.findById(routeId)).thenReturn(Optional.of(route));
        when(cpRepo.findMaxSequenceOrderByRouteId(routeId)).thenReturn(3);
        when(cpRepo.save(any(Checkpoint.class))).thenAnswer(inv -> {
            Checkpoint cp = inv.getArgument(0);
            ReflectionTestUtils.setField(cp, "id", UUID.randomUUID());
            return cp;
        });

        CheckpointResponse created = service.addCheckpoint(
                routeId,
                new CreateCheckpointRequest("Coimbatore", LocalTime.of(14, 30))
        );

        assertThat(created.sequenceOrder()).isEqualTo(4);
        assertThat(created.placeName()).isEqualTo("Coimbatore");
    }

    @Test
    void updateTrackingEnforcesDriverVehicleOwnershipAndClearsDelayReasonWhenNotDelayed() {
        UUID routeId = UUID.randomUUID();
        UUID cpId = UUID.randomUUID();
        VehicleRoute route = new VehicleRoute("TN39AB1234", "DRV-1", LocalTime.of(18, 0), null);
        ReflectionTestUtils.setField(route, "id", routeId);

        Checkpoint cp = new Checkpoint(0, "Salem", LocalTime.of(10, 0));
        ReflectionTestUtils.setField(cp, "id", cpId);
        cp.setRoute(route);
        cp.setDelayed(true);
        cp.setDelayReason("Traffic");

        when(cpRepo.findByIdAndRouteId(cpId, routeId)).thenReturn(Optional.of(cp));
        when(cpRepo.save(any(Checkpoint.class))).thenAnswer(inv -> inv.getArgument(0));

        AuthenticatedUser wrongDriver = new AuthenticatedUser(UUID.randomUUID(), "drv2", UserRole.DRIVER, "KA01XY9999");
        assertThatThrownBy(() -> service.updateTracking(
                routeId,
                cpId,
                new DriverCheckpointUpdateRequest(true, LocalTime.of(10, 15), false, null, null),
                wrongDriver
        )).isInstanceOf(ForbiddenException.class);

        AuthenticatedUser assignedDriver = new AuthenticatedUser(UUID.randomUUID(), "drv1", UserRole.DRIVER, "tn39ab1234");
        CheckpointResponse updated = service.updateTracking(
                routeId,
                cpId,
                new DriverCheckpointUpdateRequest(true, LocalTime.of(10, 15), false, false, "Ignored when not delayed"),
                assignedDriver
        );

        assertThat(updated.isReached()).isTrue();
        assertThat(updated.reachedTime()).isEqualTo(LocalTime.of(10, 15));
        assertThat(updated.isDelayed()).isFalse();
        assertThat(updated.delayReason()).isNull();
    }
}
