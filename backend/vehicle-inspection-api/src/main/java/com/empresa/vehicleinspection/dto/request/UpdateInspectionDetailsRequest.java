package com.empresa.vehicleinspection.dto.request;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.List;

public record UpdateInspectionDetailsRequest(
        @NotNull(message = "baseVersion obligatorio")
        Integer baseVersion,

        @NotBlank(message = "changeDescription obligatoria")
        @Size(max = 500, message = "changeDescription no puede exceder 500 caracteres")
        String changeDescription,

        @NotNull(message = "details obligatorio")
        List<@Valid InspectionDetailInput> details
) {
    public UpdateInspectionDetailsRequest {
        if (changeDescription != null) {
            changeDescription = changeDescription.trim();
        }
    }
}
