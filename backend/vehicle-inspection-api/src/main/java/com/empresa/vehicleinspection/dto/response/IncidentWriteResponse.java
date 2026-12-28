package com.empresa.vehicleinspection.dto.response;

import java.time.Instant;
import java.util.UUID;

public record IncidentWriteResponse(
        Long id,
        UUID uuid,
        Long inspectionId,
        Instant occurredAt,
        String description,
        Instant recordedAt,
        Long recordedByUserId,
        Integer versionNumber
) {
}
