package com.empresa.vehicleinspection.dto.response;

import java.time.Instant;

public record InspectionVersionResponse(
        Long id,
        Long inspectionId,
        Integer versionNumber,
        Instant createdAt,
        String changeDescription,
        Long changedByUserId,
        String changedByUsername
) {
}
