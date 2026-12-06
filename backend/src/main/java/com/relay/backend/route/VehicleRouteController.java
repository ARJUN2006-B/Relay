package com.relay.backend.route;

import com.relay.backend.auth.AuthenticatedUser;
import jakarta.validation.Valid;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/routes")
public class VehicleRouteController {

    private final VehicleRouteService routeService;

    public VehicleRouteController(VehicleRouteService routeService) {
        this.routeService = routeService;
    }

    @PostMapping
    @PreAuthorize("hasAnyRole('MANAGER', 'ADMIN')")
    public ResponseEntity<RouteResponse> createRoute(
            @AuthenticationPrincipal AuthenticatedUser principal,
            @Valid @RequestBody CreateRouteRequest request
    ) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(routeService.create(principal.userId(), request));
    }

    @GetMapping
    @PreAuthorize("hasAnyRole('MANAGER', 'ADMIN')")
    public ResponseEntity<Page<RouteResponse>> listRoutes(
            @RequestParam(required = false) String query,
            @PageableDefault(size = 20, sort = "createdAt", direction = Sort.Direction.DESC) Pageable pageable
    ) {
        return ResponseEntity.ok(routeService.findAll(query, pageable));
    }

    @GetMapping("/my-route")
    @PreAuthorize("hasRole('DRIVER')")
    public ResponseEntity<RouteResponse> getMyRoute(
            @AuthenticationPrincipal AuthenticatedUser principal
    ) {
        return ResponseEntity.ok(routeService.findMyRoute(principal));
    }

    @GetMapping("/{routeId}")
    @PreAuthorize("hasAnyRole('DRIVER', 'MANAGER', 'ADMIN')")
    public ResponseEntity<RouteResponse> getRouteById(
            @PathVariable UUID routeId,
            @AuthenticationPrincipal AuthenticatedUser principal
    ) {
        return ResponseEntity.ok(routeService.findById(routeId, principal));
    }

    @PutMapping("/{routeId}")
    @PreAuthorize("hasAnyRole('MANAGER', 'ADMIN')")
    public ResponseEntity<RouteResponse> updateRoute(
            @PathVariable UUID routeId,
            @Valid @RequestBody UpdateRouteRequest request
    ) {
        return ResponseEntity.ok(routeService.updateRoute(routeId, request));
    }

    @DeleteMapping("/{routeId}")
    @PreAuthorize("hasAnyRole('MANAGER', 'ADMIN')")
    public ResponseEntity<Void> deleteRoute(@PathVariable UUID routeId) {
        routeService.deleteRoute(routeId);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/{routeId}/checkpoints")
    @PreAuthorize("hasAnyRole('MANAGER', 'ADMIN')")
    public ResponseEntity<CheckpointResponse> addCheckpoint(
            @PathVariable UUID routeId,
            @Valid @RequestBody CreateCheckpointRequest request
    ) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(routeService.addCheckpoint(routeId, request));
    }

    @PutMapping("/{routeId}/checkpoints/{checkpointId}")
    @PreAuthorize("hasAnyRole('MANAGER', 'ADMIN')")
    public ResponseEntity<CheckpointResponse> editCheckpoint(
            @PathVariable UUID routeId,
            @PathVariable UUID checkpointId,
            @Valid @RequestBody UpdateCheckpointRequest request
    ) {
        return ResponseEntity.ok(routeService.editCheckpoint(routeId, checkpointId, request));
    }

    @DeleteMapping("/{routeId}/checkpoints/{checkpointId}")
    @PreAuthorize("hasAnyRole('MANAGER', 'ADMIN')")
    public ResponseEntity<Void> deleteCheckpoint(
            @PathVariable UUID routeId,
            @PathVariable UUID checkpointId
    ) {
        routeService.removeCheckpoint(routeId, checkpointId);
        return ResponseEntity.noContent().build();
    }

    @PatchMapping("/{routeId}/checkpoints/{checkpointId}/tracking")
    @PreAuthorize("hasAnyRole('DRIVER', 'MANAGER', 'ADMIN')")
    public ResponseEntity<CheckpointResponse> updateTracking(
            @PathVariable UUID routeId,
            @PathVariable UUID checkpointId,
            @Valid @RequestBody DriverCheckpointUpdateRequest request,
            @AuthenticationPrincipal AuthenticatedUser principal
    ) {
        return ResponseEntity.ok(routeService.updateTracking(routeId, checkpointId, request, principal));
    }
}
