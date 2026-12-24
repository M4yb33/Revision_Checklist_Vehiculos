package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.Inspection;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;

import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;

public interface InspectionRepository extends JpaRepository<Inspection, Long>, JpaSpecificationExecutor<Inspection> {

    Optional<Inspection> findByUuid(UUID uuid);

    Optional<Inspection> findByVehicleIdAndWeekStartDate(Long vehicleId, LocalDate weekStartDate);
}
