package com.empresa.vehicleinspection.mapper;

import com.empresa.vehicleinspection.dto.response.IncidentResponse;
import com.empresa.vehicleinspection.dto.response.InspectionDetailResponse;
import com.empresa.vehicleinspection.dto.response.InspectionResponse;
import com.empresa.vehicleinspection.entity.Incident;
import com.empresa.vehicleinspection.entity.Inspection;
import com.empresa.vehicleinspection.entity.InspectionDetail;

import java.time.ZoneOffset;
import java.util.List;

public final class InspectionMapper {

    private InspectionMapper() {
    }

    public static InspectionResponse toResponse(
            Inspection inspection,
            Integer versionNumber,
            String licensePlate,
            List<InspectionDetailResponse> details,
            List<IncidentResponse> incidents
    ) {
        return new InspectionResponse(
                inspection.getId(),
                inspection.getUuid(),
                inspection.getWeekStartDate(),
                inspection.getStatus(),
                inspection.getDepartment().getId(),
                inspection.getVehicle().getId(),
                licensePlate,
                inspection.getDriver().getId(),
                inspection.getInspector().getId(),
                inspection.getChecklistVersion().getId(),
                versionNumber,
                details,
                incidents
        );
    }

    public static InspectionDetailResponse toDetailResponse(InspectionDetail detail) {
        return new InspectionDetailResponse(
                detail.getId(),
                detail.getChecklistItem().getId(),
                detail.getInspectionDate(),
                detail.getResult(),
                detail.getComment(),
                detail.getRecordedByUser().getId(),
                detail.getRecordedAt() == null
                        ? null
                        : detail.getRecordedAt().atOffset(ZoneOffset.UTC).toInstant()
        );
    }

    public static IncidentResponse toIncidentResponse(Incident incident) {
        return new IncidentResponse(
                incident.getId(),
                incident.getUuid(),
                incident.getOccurredAt().atOffset(ZoneOffset.UTC).toInstant(),
                incident.getDescription(),
                incident.getRecordedAt() == null
                        ? null
                        : incident.getRecordedAt().atOffset(ZoneOffset.UTC).toInstant(),
                incident.getRecordedByUser() == null ? null : incident.getRecordedByUser().getId()
        );
    }
}
