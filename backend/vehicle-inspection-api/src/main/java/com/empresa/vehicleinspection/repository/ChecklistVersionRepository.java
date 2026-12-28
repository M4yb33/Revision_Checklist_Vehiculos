package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.ChecklistVersion;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface ChecklistVersionRepository extends JpaRepository<ChecklistVersion, Long> {

    Optional<ChecklistVersion> findFirstByOrderByVersionNumberDesc();
}
