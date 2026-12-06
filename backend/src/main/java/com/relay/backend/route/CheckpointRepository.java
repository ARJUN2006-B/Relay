package com.relay.backend.route;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface CheckpointRepository extends JpaRepository<Checkpoint, UUID> {

    Optional<Checkpoint> findByIdAndRouteId(UUID id, UUID routeId);

    @Query("""
            SELECT c FROM Checkpoint c
            WHERE c.route.id IN :routeIds
            ORDER BY c.route.id ASC, c.sequenceOrder ASC
            """)
    List<Checkpoint> findAllByRouteIdInOrdered(@Param("routeIds") List<UUID> routeIds);

    @Query("SELECT c FROM Checkpoint c JOIN FETCH c.route WHERE c.id = :checkpointId")
    Optional<Checkpoint> findByIdWithRoute(@Param("checkpointId") UUID checkpointId);

    @Query("SELECT COALESCE(MAX(c.sequenceOrder), -1) FROM Checkpoint c WHERE c.route.id = :routeId")
    int findMaxSequenceOrderByRouteId(@Param("routeId") UUID routeId);

    long countByIsReachedTrue();

    long countByIsDelayedTrue();
}
