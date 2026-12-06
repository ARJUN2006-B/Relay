package com.relay.backend.route;

import com.relay.backend.auth.AuthenticatedUser;
import com.relay.backend.common.BadRequestException;
import com.relay.backend.common.ForbiddenException;
import com.relay.backend.common.ResourceNotFoundException;
import com.relay.backend.user.User;
import com.relay.backend.user.UserRepository;
import com.relay.backend.user.UserRole;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Collections;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
public class VehicleRouteService {

    private final VehicleRouteRepository routeRepo;
    private final CheckpointRepository cpRepo;
    private final UserRepository userRepo;

    public VehicleRouteService(
            VehicleRouteRepository routeRepo,
            CheckpointRepository cpRepo,
            UserRepository userRepo
    ) {
        this.routeRepo = routeRepo;
        this.cpRepo = cpRepo;
        this.userRepo = userRepo;
    }

    @Transactional
    public RouteResponse create(UUID managerId, CreateRouteRequest req) {
        User manager = userRepo.findById(managerId)
                .orElseThrow(() -> new ResourceNotFoundException("User account does not exist."));

        String plate = normalizePlate(req.vehiclePlate());
        String driverNum = normalizeDriverNumber(req.driverNumber());

        VehicleRoute route = new VehicleRoute(plate, driverNum, req.finalEstimatedTime(), manager);
        for (int order = 0; order < req.checkpoints().size(); order++) {
            CreateCheckpointRequest item = req.checkpoints().get(order);
            route.addCheckpoint(new Checkpoint(order, item.placeName().trim(), item.estimatedTime()));
        }

        return RouteResponse.from(routeRepo.save(route));
    }

    @Transactional(readOnly = true)
    public Page<RouteResponse> findAll(String query, Pageable pageable) {
        Page<VehicleRoute> page = (query == null || query.isBlank())
                ? routeRepo.findAll(pageable)
                : routeRepo.searchByPlateOrDriverNumber(query.trim(), pageable);

        if (page.isEmpty()) {
            return Page.empty(pageable);
        }

        List<UUID> routeIds = page.getContent().stream().map(VehicleRoute::getId).toList();
        Map<UUID, List<Checkpoint>> byRoute = cpRepo.findAllByRouteIdInOrdered(routeIds)
                .stream()
                .collect(Collectors.groupingBy(c -> c.getRoute().getId()));

        return page.map(r -> RouteResponse.from(r, byRoute.getOrDefault(r.getId(), Collections.emptyList())));
    }

    @Transactional(readOnly = true)
    public RouteResponse findById(UUID routeId, AuthenticatedUser principal) {
        VehicleRoute route = routeRepo.findByIdWithCheckpoints(routeId)
                .orElseThrow(() -> new ResourceNotFoundException("Route not found."));
        assertDriverCanAccessRoute(principal, route);
        return RouteResponse.from(route);
    }

    @Transactional(readOnly = true)
    public RouteResponse findMyRoute(AuthenticatedUser principal) {
        String plate = principal.vehiclePlate();
        if (plate == null || plate.isBlank()) {
            throw new BadRequestException("No vehicle plate is associated with your account.");
        }

        List<VehicleRoute> routes = routeRepo.findAllByVehiclePlateWithCheckpoints(plate.trim());
        if (routes.isEmpty()) {
            throw new ResourceNotFoundException("No route assigned for vehicle plate \"" + plate.trim() + "\".");
        }
        return RouteResponse.from(routes.getFirst());
    }

    @Transactional
    public RouteResponse updateRoute(UUID routeId, UpdateRouteRequest req) {
        VehicleRoute route = routeRepo.findByIdWithCheckpoints(routeId)
                .orElseThrow(() -> new ResourceNotFoundException("Route not found."));

        route.setVehiclePlate(normalizePlate(req.vehiclePlate()));
        route.setDriverNumber(normalizeDriverNumber(req.driverNumber()));
        route.setFinalEstimatedTime(req.finalEstimatedTime());

        return RouteResponse.from(routeRepo.save(route));
    }

    @Transactional
    public void deleteRoute(UUID routeId) {
        VehicleRoute route = routeRepo.findById(routeId)
                .orElseThrow(() -> new ResourceNotFoundException("Route not found."));
        routeRepo.delete(route);
    }

    @Transactional
    public CheckpointResponse addCheckpoint(UUID routeId, CreateCheckpointRequest req) {
        VehicleRoute route = routeRepo.findById(routeId)
                .orElseThrow(() -> new ResourceNotFoundException("Route not found."));

        int nextOrder = cpRepo.findMaxSequenceOrderByRouteId(routeId) + 1;
        Checkpoint cp = new Checkpoint(nextOrder, req.placeName().trim(), req.estimatedTime());
        cp.setRoute(route);
        return CheckpointResponse.from(cpRepo.save(cp));
    }

    @Transactional
    public CheckpointResponse editCheckpoint(UUID routeId, UUID checkpointId, UpdateCheckpointRequest req) {
        Checkpoint cp = cpRepo.findByIdAndRouteId(checkpointId, routeId)
                .orElseThrow(() -> new ResourceNotFoundException("Checkpoint not found for route."));

        cp.setPlaceName(req.placeName().trim());
        cp.setEstimatedTime(req.estimatedTime());
        return CheckpointResponse.from(cpRepo.save(cp));
    }

    @Transactional
    public void removeCheckpoint(UUID routeId, UUID checkpointId) {
        Checkpoint cp = cpRepo.findByIdAndRouteId(checkpointId, routeId)
                .orElseThrow(() -> new ResourceNotFoundException("Checkpoint not found for route."));
        cpRepo.delete(cp);
    }

    @Transactional
    public CheckpointResponse updateTracking(
            UUID routeId,
            UUID checkpointId,
            DriverCheckpointUpdateRequest req,
            AuthenticatedUser principal
    ) {
        Checkpoint cp = cpRepo.findByIdAndRouteId(checkpointId, routeId)
                .orElseThrow(() -> new ResourceNotFoundException("Checkpoint not found for route."));

        assertDriverCanAccessRoute(principal, cp.getRoute());

        if (req.isReached() != null) {
            cp.setReached(req.isReached());
        }

        if (Boolean.TRUE.equals(req.clearReachedTime())) {
            cp.setReachedTime(null);
        } else if (req.reachedTime() != null) {
            cp.setReachedTime(req.reachedTime());
        }

        if (req.isDelayed() != null) {
            cp.setDelayed(req.isDelayed());
            if (!req.isDelayed()) {
                cp.setDelayReason(null);
            }
        }

        if (req.delayReason() != null && cp.isDelayed()) {
            String trimmedReason = req.delayReason().trim();
            cp.setDelayReason(trimmedReason.isEmpty() ? null : trimmedReason);
        }

        return CheckpointResponse.from(cpRepo.save(cp));
    }

    private void assertDriverCanAccessRoute(AuthenticatedUser principal, VehicleRoute route) {
        if (principal.role() != UserRole.DRIVER) {
            return;
        }
        String driverPlate = principal.vehiclePlate();
        if (driverPlate == null || driverPlate.isBlank()
                || !driverPlate.trim().equalsIgnoreCase(route.getVehiclePlate())) {
            throw new ForbiddenException("You do not have access to this vehicle route.");
        }
    }

    private String normalizePlate(String plate) {
        return plate.trim().toUpperCase(Locale.ROOT);
    }

    private String normalizeDriverNumber(String driverNumber) {
        return driverNumber == null ? "" : driverNumber.trim();
    }
}
