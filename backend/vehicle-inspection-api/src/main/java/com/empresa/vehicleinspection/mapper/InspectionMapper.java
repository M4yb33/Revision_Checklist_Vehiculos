package com.empresa.vehicleinspection.mapper;

import com.empresa.vehicleinspection.dto.response.IncidentResponse;
import com.empresa.vehicleinspection.dto.response.InspectionDetailResponse;
import com.empresa.vehicleinspection.dto.response.InspectionResponse;
import com.empresa.vehicleinspection.dto.response.InspectionVersionResponse;
import com.empresa.vehicleinspection.entity.Incident;
import com.empresa.vehicleinspection.entity.Inspection;
import com.empresa.vehicleinspection.entity.InspectionDetail;
import com.empresa.vehicleinspection.entity.InspectionVersion;
import com.empresa.vehicleinspection.entity.User;

import java.time.ZoneOffset;
import java.util.List;
import java.util.Objects;
import java.util.stream.Collectors;
import java.util.stream.Stream;

public final class InspectionMapper {

    private InspectionMapper() {
    }

    public static InspectionResponse toResponse(
            Inspection inspection,
            Integer versionNumber,
            List<InspectionDetailResponse> details,
            List<IncidentResponse> incidents,
            InspectionVersion closingVersion
    ) {
        return new InspectionResponse(
                inspection.getId(),
                inspection.getUuid(),
                inspection.getWeekStartDate(),
                inspection.getStatus(),
                inspection.getDepartment().getId(),
                inspection.getVehicle().getId(),
                inspection.getVehicle().getLicensePlate(),
                inspection.getDriver().getId(),
                inspection.getInspector().getId(),
                inspection.getChecklistVersion().getId(),
                versionNumber,
                details,
                incidents,
                inspection.getDepartment().getName(),
                inspection.getVehicle().getVehicleNumber(),
                fullName(
                        inspection.getDriver().getFirstName(),
                        inspection.getDriver().getMiddleName(),
                        inspection.getDriver().getLastName(),
                        inspection.getDriver().getSecondLastName()
                ),
                fullName(
                        inspection.getInspector().getFirstName(),
                        inspection.getInspector().getMiddleName(),
                        inspection.getInspector().getLastName(),
                        inspection.getInspector().getSecondLastName()
                ),
                closingVersion == null
                        ? null
                        : closingVersion.getCreatedAt().atOffset(ZoneOffset.UTC).toInstant(),
                closingVersion == null ? null : closingVersion.getChangedByUser().getId()
        );
    }

    public static InspectionVersionResponse toVersionResponse(InspectionVersion version) {
        User actor = version.getChangedByUser();
        String username = actor.getUsername();
        String displayName = username == null || username.isBlank()
                ? fullName(
                        actor.getFirstName(),
                        actor.getMiddleName(),
                        actor.getLastName(),
                        actor.getSecondLastName()
                )
                : username.trim();
        return new InspectionVersionResponse(
                version.getId(),
                version.getInspection().getId(),
                version.getVersionNumber(),
                version.getCreatedAt().atOffset(ZoneOffset.UTC).toInstant(),
                version.getChangeDescription(),
                actor.getId(),
                displayName.isBlank() ? null : displayName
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

    private static String fullName(String... parts) {
        return Stream.of(parts)
                .filter(Objects::nonNull)
                .map(String::trim)
                .filter(part -> !part.isEmpty())
                .collect(Collectors.joining(" "));
    }
}
