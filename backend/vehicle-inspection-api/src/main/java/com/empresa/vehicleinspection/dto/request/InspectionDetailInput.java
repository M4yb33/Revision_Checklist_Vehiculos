package com.empresa.vehicleinspection.dto.request;

import com.empresa.vehicleinspection.entity.InspectionResult;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record InspectionDetailInput(
        @NotNull(message = "checklistItemId obligatorio")
        Long checklistItemId,

        InspectionResult result,

        @Size(max = 500, message = "comment no puede exceder 500 caracteres")
        String comment
) {
}
