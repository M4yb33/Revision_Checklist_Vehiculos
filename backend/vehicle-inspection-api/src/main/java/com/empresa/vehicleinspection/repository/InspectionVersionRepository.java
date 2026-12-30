package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.InspectionVersion;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface InspectionVersionRepository extends JpaRepository<InspectionVersion, Long> {

    Optional<InspectionVersion> findFirstByInspectionIdOrderByVersionNumberDesc(Long inspectionId);

    @EntityGraph(attributePaths = "changedByUser")
    List<InspectionVersion> findByInspectionIdOrderByVersionNumberAsc(Long inspectionId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("""
            select version from InspectionVersion version
            where version.inspection.id = :inspectionId
            order by version.versionNumber desc
            """)
    List<InspectionVersion> findLatestForUpdate(
            @Param("inspectionId") Long inspectionId,
            Pageable pageable
    );

    @Query("""
            select new com.empresa.vehicleinspection.repository.InspectionVersionNumber(
                version.inspection.id, version.versionNumber
            )
            from InspectionVersion version
            where version.inspection.id in :inspectionIds
              and version.versionNumber = (
                  select max(latest.versionNumber)
                  from InspectionVersion latest
                  where latest.inspection.id = version.inspection.id
              )
            """)
    List<InspectionVersionNumber> findLatestVersionNumbers(
            @Param("inspectionIds") Collection<Long> inspectionIds
    );
}
