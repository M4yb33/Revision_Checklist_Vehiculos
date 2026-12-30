package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.Incident;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface IncidentRepository extends JpaRepository<Incident, Long> {

    List<Incident> findByInspectionIdOrderByOccurredAtAsc(Long inspectionId);

    Optional<Incident> findByUuid(UUID uuid);
}
