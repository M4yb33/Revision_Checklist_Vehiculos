package com.empresa.vehicleinspection.dto.response;

import java.time.LocalDate;

public record UpdateInspectionDetailsResponse(
        Long inspectionId,
        LocalDate inspectionDate,
        Integer versionNumber,
        Integer savedDetails
) {
}
