package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.ChecklistVersion;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;

import java.util.List;
import java.util.Optional;

public interface ChecklistVersionRepository extends JpaRepository<ChecklistVersion, Long> {

    Optional<ChecklistVersion> findFirstByOrderByVersionNumberDesc();

    Optional<ChecklistVersion> findByVersionNumber(Integer versionNumber);

    List<ChecklistVersion> findAllByOrderByVersionNumberAsc();

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select version from ChecklistVersion version where version.versionNumber = 1")
    Optional<ChecklistVersion> lockInitialVersion();
}
