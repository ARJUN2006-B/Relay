package com.relay.backend.route;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface VehicleRouteRepository extends JpaRepository<VehicleRoute, UUID> {

    @Query("""
            SELECT r FROM VehicleRoute r
            WHERE LOWER(r.vehiclePlate) LIKE LOWER(CONCAT('%', :query, '%'))
               OR LOWER(r.driverNumber) LIKE LOWER(CONCAT('%', :query, '%'))
            """)
    Page<VehicleRoute> searchByPlateOrDriverNumber(@Param("query") String query, Pageable pageable);

    @Query("SELECT DISTINCT r FROM VehicleRoute r LEFT JOIN FETCH r.checkpoints WHERE r.id = :routeId")
    Optional<VehicleRoute> findByIdWithCheckpoints(@Param("routeId") UUID routeId);

    @Query("""
            SELECT DISTINCT r FROM VehicleRoute r
            LEFT JOIN FETCH r.checkpoints
            WHERE LOWER(r.vehiclePlate) = LOWER(:plate)
            ORDER BY r.createdAt DESC
            """)
    List<VehicleRoute> findAllByVehiclePlateWithCheckpoints(@Param("plate") String vehiclePlate);

    @Query("""
            SELECT DISTINCT r FROM VehicleRoute r
            LEFT JOIN FETCH r.checkpoints
            WHERE LOWER(r.vehiclePlate) = LOWER(:query) OR LOWER(r.driverNumber) = LOWER(:query)
            ORDER BY r.createdAt DESC
            """)
    List<VehicleRoute> findAllByVehiclePlateOrDriverNumberWithCheckpoints(@Param("query") String query);
}
