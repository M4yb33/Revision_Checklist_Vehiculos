package com.empresa.vehicleinspection.dto.response;

import com.empresa.vehicleinspection.entity.RecordStatus;

public record ChecklistItemResponse(
        Long id,
        Integer itemNumber,
        String description,
        RecordStatus status
) {
}
