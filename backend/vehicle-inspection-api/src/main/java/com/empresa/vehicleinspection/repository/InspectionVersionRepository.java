package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.InspectionVersion;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface InspectionVersionRepository extends JpaRepository<InspectionVersion, Long> {

    Optional<InspectionVersion> findFirstByInspectionIdOrderByVersionNumberDesc(Long inspectionId);
}
