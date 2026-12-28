package com.empresa.vehicleinspection.dto.response;

import java.time.Instant;
import java.util.UUID;

public record IncidentResponse(
        Long id,
        UUID uuid,
        Instant occurredAt,
        String description,
        Instant recordedAt,
        Long recordedByUserId
) {
}
