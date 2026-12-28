package com.empresa.vehicleinspection.dto.response;

import com.empresa.vehicleinspection.entity.InspectionResult;

import java.time.LocalDate;

public record InspectionDetailResponse(
        Long id,
        Long checklistItemId,
        LocalDate inspectionDate,
        InspectionResult result,
        String comment,
        Long recordedByUserId
) {
}
