package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.Inspection;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface InspectionRepository extends JpaRepository<Inspection, Long>, JpaSpecificationExecutor<Inspection> {

    @EntityGraph(attributePaths = {"department", "vehicle", "driver", "inspector", "checklistVersion"})
    Optional<Inspection> findByUuid(UUID uuid);

    @Override
    @EntityGraph(attributePaths = {"department", "vehicle", "driver", "inspector", "checklistVersion"})
    Optional<Inspection> findById(Long id);

    Optional<Inspection> findByVehicleIdAndWeekStartDate(Long vehicleId, LocalDate weekStartDate);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select inspection from Inspection inspection where inspection.id = :id")
    Optional<Inspection> findByIdForUpdate(@Param("id") Long id);

    @Override
    @EntityGraph(attributePaths = {"department", "vehicle", "driver", "inspector", "checklistVersion"})
    List<Inspection> findAll(Specification<Inspection> specification, Sort sort);
}
