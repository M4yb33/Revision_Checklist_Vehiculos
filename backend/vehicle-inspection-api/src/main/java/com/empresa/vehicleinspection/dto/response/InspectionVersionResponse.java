package com.empresa.vehicleinspection.dto.response;

import io.swagger.v3.oas.annotations.media.Schema;

import java.time.Instant;

public record InspectionVersionResponse(
        Long id,
        Long inspectionId,
        Integer versionNumber,
        Instant createdAt,
        String changeDescription,
        Long changedByUserId,
        @Schema(
                description = "Username del responsable; si no existe, nombre completo; null si no hay nombre. "
                        + "Nunca incluye la cedula."
        )
        String changedByUsername
) {
}
