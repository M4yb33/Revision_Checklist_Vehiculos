package com.empresa.vehicleinspection.dto.response;

import com.empresa.vehicleinspection.entity.InspectionStatus;

import java.time.Instant;

public record CompleteInspectionResponse(
        Long inspectionId,
        InspectionStatus status,
        Integer versionNumber,
        Instant closedAt,
        Long closedByUserId
) {
}
