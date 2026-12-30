package com.empresa.vehicleinspection.dto.response;

import java.time.Instant;
import java.util.List;

public record ChecklistVersionResponse(
        Long id,
        Integer versionNumber,
        Instant createdAt,
        Long createdByUserId,
        String changeDescription,
        List<ChecklistItemResponse> items
) {
}
