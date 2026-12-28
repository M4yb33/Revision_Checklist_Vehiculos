package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.Inspection;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface InspectionRepository extends JpaRepository<Inspection, Long>, JpaSpecificationExecutor<Inspection> {

    Optional<Inspection> findByUuid(UUID uuid);

    Optional<Inspection> findByVehicleIdAndWeekStartDate(Long vehicleId, LocalDate weekStartDate);

    @Override
    @EntityGraph(attributePaths = {"department", "vehicle", "driver", "inspector", "checklistVersion"})
    List<Inspection> findAll(Specification<Inspection> specification, Sort sort);
}
