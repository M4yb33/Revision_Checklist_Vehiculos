package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.InspectionVersion;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface InspectionVersionRepository extends JpaRepository<InspectionVersion, Long> {

    Optional<InspectionVersion> findFirstByInspectionIdOrderByVersionNumberDesc(Long inspectionId);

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
