package com.empresa.vehicleinspection.dto.request;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.Instant;
import java.util.UUID;

public record CreateIncidentRequest(
        @NotNull(message = "uuid de la novedad obligatorio")
        UUID uuid,

        @NotNull(message = "occurredAt obligatorio")
        Instant occurredAt,

        @NotNull(message = "description obligatoria")
        @Size(max = 1000, message = "description no puede exceder 1000 caracteres")
        String description
) {
}
