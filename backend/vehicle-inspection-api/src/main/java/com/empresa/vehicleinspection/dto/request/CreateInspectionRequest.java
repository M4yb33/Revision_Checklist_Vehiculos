package com.empresa.vehicleinspection.dto.request;

import com.empresa.vehicleinspection.entity.InspectionStatus;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;

import java.time.LocalDate;
import java.util.UUID;

public record CreateInspectionRequest(
        @NotNull(message = "uuid obligatorio")
        UUID uuid,

        @NotNull(message = "weekStartDate obligatorio")
        LocalDate weekStartDate,

        InspectionStatus status,

        @NotNull(message = "departmentId obligatorio")
        Long departmentId,

        @NotNull(message = "vehicleId obligatorio")
        Long vehicleId,

        @NotNull(message = "driverId obligatorio")
        Long driverId,

        @Valid
        CreateIncidentRequest incident
) {
}
