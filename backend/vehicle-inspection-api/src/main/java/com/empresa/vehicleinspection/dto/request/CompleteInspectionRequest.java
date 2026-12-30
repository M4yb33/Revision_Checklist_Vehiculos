package com.empresa.vehicleinspection.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

public record CompleteInspectionRequest(
        @NotNull(message = "baseVersion obligatorio")
        @Positive(message = "baseVersion debe ser un valor positivo")
        Integer baseVersion,

        @NotBlank(message = "changeDescription obligatoria")
        @Size(max = 500, message = "changeDescription no puede exceder 500 caracteres")
        String changeDescription
) {
    public CompleteInspectionRequest {
        if (changeDescription != null) {
            changeDescription = changeDescription.trim();
        }
    }
}
