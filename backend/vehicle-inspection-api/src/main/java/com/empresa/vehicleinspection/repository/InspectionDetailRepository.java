package com.empresa.vehicleinspection.repository;

import com.empresa.vehicleinspection.entity.InspectionDetail;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDate;
import java.util.List;

public interface InspectionDetailRepository extends JpaRepository<InspectionDetail, Long> {

    List<InspectionDetail> findByInspectionIdOrderByInspectionDateAscChecklistItemItemNumberAsc(Long inspectionId);

    List<InspectionDetail> findByInspectionIdAndInspectionDateOrderByChecklistItemItemNumberAsc(
            Long inspectionId,
            LocalDate inspectionDate
    );
}
