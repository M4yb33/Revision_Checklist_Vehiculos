package com.empresa.vehicleinspection.dto.response;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.empresa.vehicleinspection.entity.InspectionStatus;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@JsonInclude(JsonInclude.Include.NON_NULL)
public record InspectionResponse(
        Long id,
        UUID uuid,
        LocalDate weekStartDate,
        InspectionStatus status,
        Long departmentId,
        Long vehicleId,
        String licensePlate,
        Long driverId,
        Long inspectorId,
        Long checklistVersionId,
        Integer versionNumber,
        List<InspectionDetailResponse> details,
        List<IncidentResponse> incidents
) {
}
