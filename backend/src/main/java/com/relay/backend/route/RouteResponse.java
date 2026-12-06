package com.relay.backend.route;

import com.fasterxml.jackson.annotation.JsonFormat;

import java.time.Instant;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

public record RouteResponse(
        UUID id,
        String vehiclePlate,
        String driverNumber,
        @JsonFormat(pattern = "HH:mm")
        LocalTime finalEstimatedTime,
        List<CheckpointResponse> checkpoints,
        Instant createdAt,
        Instant updatedAt
) {

    public static RouteResponse from(VehicleRoute route, List<Checkpoint> checkpoints) {
        return new RouteResponse(
                route.getId(),
                route.getVehiclePlate(),
                route.getDriverNumber(),
                route.getFinalEstimatedTime(),
                checkpoints.stream().map(CheckpointResponse::from).toList(),
                route.getCreatedAt(),
                route.getUpdatedAt()
        );
    }

    public static RouteResponse from(VehicleRoute route) {
        return from(route, route.getCheckpoints());
    }
}
