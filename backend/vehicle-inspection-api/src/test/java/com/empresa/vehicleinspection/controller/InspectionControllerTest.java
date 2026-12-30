package com.empresa.vehicleinspection.controller;

import com.empresa.vehicleinspection.dto.response.IncidentResponse;
import com.empresa.vehicleinspection.dto.response.IncidentWriteResponse;
import com.empresa.vehicleinspection.dto.response.CompleteInspectionResponse;
import com.empresa.vehicleinspection.dto.response.InspectionDetailResponse;
import com.empresa.vehicleinspection.dto.response.InspectionResponse;
import com.empresa.vehicleinspection.dto.response.InspectionVersionResponse;
import com.empresa.vehicleinspection.dto.response.UpdateInspectionDetailsResponse;
import com.empresa.vehicleinspection.entity.InspectionResult;
import com.empresa.vehicleinspection.entity.InspectionStatus;
import com.empresa.vehicleinspection.exception.ConflictException;
import com.empresa.vehicleinspection.exception.GlobalExceptionHandler;
import com.empresa.vehicleinspection.exception.ResourceNotFoundException;
import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.security.JwtTokenService;
import com.empresa.vehicleinspection.security.SecurityErrorResponseWriter;
import com.empresa.vehicleinspection.service.InspectionService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.notNullValue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = InspectionController.class)
@AutoConfigureMockMvc(addFilters = false)
@Import(GlobalExceptionHandler.class)
@ActiveProfiles("test")
class InspectionControllerTest {

    private static final UUID INSPECTION_UUID = UUID.fromString("11111111-1111-1111-1111-111111111111");
    private static final UUID INCIDENT_UUID = UUID.fromString("55555555-5555-5555-5555-555555555555");
    private static final String VALID_BODY = """
            {
              "uuid": "11111111-1111-1111-1111-111111111111",
              "weekStartDate": "2026-12-21",
              "departmentId": 1,
              "vehicleId": 1,
              "driverId": 1
            }
            """;

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private InspectionService inspectionService;

    @MockitoBean
    private JwtTokenService jwtTokenService;

    @MockitoBean
    private UserRepository userRepository;

    @MockitoBean
    private SecurityErrorResponseWriter securityErrorResponseWriter;

    @Test
    void createReturns201WhenNewInspection() throws Exception {
        InspectionResponse response = baseResponse();
        when(inspectionService.create(any())).thenReturn(new InspectionService.CreateInspectionResult(response, true));

        mockMvc.perform(post("/api/v1/inspections")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(VALID_BODY))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").value(10))
                .andExpect(jsonPath("$.uuid").value(INSPECTION_UUID.toString()))
                .andExpect(jsonPath("$.weekStartDate").value("2026-12-21"))
                .andExpect(jsonPath("$.status").value("DRAFT"))
                .andExpect(jsonPath("$.departmentId").value(1))
                .andExpect(jsonPath("$.vehicleId").value(1))
                .andExpect(jsonPath("$.driverId").value(1))
                .andExpect(jsonPath("$.inspectorId").value(1))
                .andExpect(jsonPath("$.checklistVersionId").value(1))
                .andExpect(jsonPath("$.versionNumber").value(1))
                .andExpect(jsonPath("$.details").doesNotExist())
                .andExpect(jsonPath("$.incidents").doesNotExist())
                .andExpect(jsonPath("$.driverNationalId").doesNotExist())
                .andExpect(jsonPath("$.inspectorNationalId").doesNotExist());
    }

    @Test
    void createReturns200WhenUuidAlreadyExists() throws Exception {
        when(inspectionService.create(any()))
                .thenReturn(new InspectionService.CreateInspectionResult(baseResponse(), false));

        mockMvc.perform(post("/api/v1/inspections")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(VALID_BODY))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(10));
    }

    @Test
    void createReturns400OnValidationError() throws Exception {
        mockMvc.perform(post("/api/v1/inspections")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"))
                .andExpect(jsonPath("$.fieldErrors", hasSize(5)));
    }

    @Test
    void createRejectsBlankIncidentDescription() throws Exception {
        String body = """
                {
                  "uuid": "11111111-1111-1111-1111-111111111111",
                  "weekStartDate": "2026-12-21",
                  "departmentId": 1,
                  "vehicleId": 1,
                  "driverId": 1,
                  "incident": {
                    "uuid": "55555555-5555-5555-5555-555555555555",
                    "occurredAt": "2026-12-21T09:00:00Z",
                    "description": "   "
                  }
                }
                """;

        mockMvc.perform(post("/api/v1/inspections")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fieldErrors[0].field").value("incident.description"));
    }

    @Test
    void createReturns409OnConflict() throws Exception {
        when(inspectionService.create(any()))
                .thenThrow(new ConflictException("CONFLICT", "Ya existe una hoja para este vehiculo y semana"));

        mockMvc.perform(post("/api/v1/inspections")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(VALID_BODY))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("CONFLICT"));
    }

    @Test
    void listReturnsFilteredInspectionsWithLicensePlate() throws Exception {
        when(inspectionService.list(eq(1L), eq(null), eq(InspectionStatus.DRAFT),
                eq(LocalDate.of(2026, 12, 21)), eq(LocalDate.of(2026, 12, 28))))
                .thenReturn(List.of(new InspectionResponse(
                        10L, INSPECTION_UUID, LocalDate.of(2026, 12, 21), InspectionStatus.DRAFT,
                        1L, 1L, "PBA-1234", 1L, 1L, 1L, 1, null, null
                )));

        mockMvc.perform(get("/api/v1/inspections")
                        .param("vehicleId", "1")
                        .param("status", "DRAFT")
                        .param("from", "2026-12-21")
                        .param("to", "2026-12-28"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].licensePlate").value("PBA-1234"))
                .andExpect(jsonPath("$[0].driverNationalId").doesNotExist())
                .andExpect(jsonPath("$[0].inspectorNationalId").doesNotExist());
    }

    @Test
    void getByIdReturnsFullInspection() throws Exception {
        InspectionResponse response = new InspectionResponse(
                10L, INSPECTION_UUID, LocalDate.of(2026, 12, 21), InspectionStatus.DRAFT,
                1L, 1L, "PBA-1234", 1L, 1L, 1L, 2,
                List.of(new InspectionDetailResponse(100L, 1L, LocalDate.of(2026, 12, 21),
                        InspectionResult.GOOD, null, 1L, Instant.parse("2026-12-21T08:30:00Z"))),
                List.of(new IncidentResponse(5L, UUID.randomUUID(),
                        Instant.parse("2026-12-21T08:30:00Z"), "Vehiculo en taller",
                        Instant.parse("2026-12-21T08:31:00Z"), 1L))
        );
        when(inspectionService.getById(10L)).thenReturn(response);

        mockMvc.perform(get("/api/v1/inspections/10"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.versionNumber").value(2))
                .andExpect(jsonPath("$.details", hasSize(1)))
                .andExpect(jsonPath("$.details[0].result").value("GOOD"))
                .andExpect(jsonPath("$.incidents", hasSize(1)))
                .andExpect(jsonPath("$.incidents[0].occurredAt").value("2026-12-21T08:30:00Z"))
                .andExpect(jsonPath("$.driverNationalId").doesNotExist())
                .andExpect(jsonPath("$.inspectorNationalId").doesNotExist())
                .andExpect(jsonPath("$.timestamp").doesNotExist());
    }

    @Test
    void getByIdReturns404WhenMissing() throws Exception {
        when(inspectionService.getById(99L)).thenThrow(new ResourceNotFoundException("Revision no encontrada: 99"));

        mockMvc.perform(get("/api/v1/inspections/99"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("NOT_FOUND"))
                .andExpect(jsonPath("$.timestamp", notNullValue()));
    }

    @Test
    void completeReturnsClosureAudit() throws Exception {
        when(inspectionService.complete(eq(10L), any()))
                .thenReturn(new CompleteInspectionResponse(
                        10L,
                        InspectionStatus.COMPLETED,
                        3,
                        Instant.parse("2026-12-21T12:00:00Z"),
                        1L
                ));

        mockMvc.perform(post("/api/v1/inspections/10/complete")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "baseVersion": 2,
                                  "changeDescription": "Cierre semanal"
                                }
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.inspectionId").value(10))
                .andExpect(jsonPath("$.status").value("COMPLETED"))
                .andExpect(jsonPath("$.versionNumber").value(3))
                .andExpect(jsonPath("$.closedAt").value("2026-12-21T12:00:00Z"))
                .andExpect(jsonPath("$.closedByUserId").value(1));
    }

    @Test
    void completeReturns404WhenInspectionDoesNotExist() throws Exception {
        when(inspectionService.complete(eq(99L), any()))
                .thenThrow(new ResourceNotFoundException("Revision no encontrada: 99"));

        mockMvc.perform(post("/api/v1/inspections/99/complete")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"baseVersion": 1, "changeDescription": "Cierre"}
                                """))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("NOT_FOUND"));
    }

    @Test
    void completeReturns400WhenRequestIsInvalid() throws Exception {
        mockMvc.perform(post("/api/v1/inspections/10/complete")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"baseVersion": null, "changeDescription": ""}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
    }

    @Test
    void completeReturns400WhenBaseVersionIsNotPositive() throws Exception {
        mockMvc.perform(post("/api/v1/inspections/10/complete")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"baseVersion": 0, "changeDescription": "Cierre"}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fieldErrors[0].field").value("baseVersion"));
    }

    @Test
    void completeReturns409WhenBaseVersionIsStale() throws Exception {
        when(inspectionService.complete(eq(10L), any()))
                .thenThrow(new ConflictException("CONFLICT", "La revision fue modificada"));

        mockMvc.perform(post("/api/v1/inspections/10/complete")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"baseVersion": 1, "changeDescription": "Cierre"}
                                """))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("CONFLICT"));
    }

    @Test
    void getVersionsReturnsAscendingInspectionHistory() throws Exception {
        when(inspectionService.getVersions(10L)).thenReturn(List.of(
                new InspectionVersionResponse(
                        1L, 10L, 1, Instant.parse("2026-12-21T08:00:00Z"),
                        "Creacion de hoja de revision", 1L, "inspector1"
                ),
                new InspectionVersionResponse(
                        2L, 10L, 2, Instant.parse("2026-12-21T12:00:00Z"),
                        "Cierre semanal", 1L, "inspector1"
                )
        ));

        mockMvc.perform(get("/api/v1/inspections/10/versions"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].versionNumber").value(1))
                .andExpect(jsonPath("$[1].versionNumber").value(2))
                .andExpect(jsonPath("$[1].changedByUserId").value(1))
                .andExpect(jsonPath("$[1].changedByUsername").value("inspector1"));
    }

    @Test
    void getVersionsReturns404ForMissingInspection() throws Exception {
        when(inspectionService.getVersions(99L))
                .thenThrow(new ResourceNotFoundException("Revision no encontrada: 99"));

        mockMvc.perform(get("/api/v1/inspections/99/versions"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("NOT_FOUND"));
    }

    @Test
    void getVersionsReturns400ForNonNumericInspectionId() throws Exception {
        mockMvc.perform(get("/api/v1/inspections/not-a-number/versions"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void saveDetailsReturns409WhenInspectionIsClosed() throws Exception {
        when(inspectionService.saveDetails(eq(10L), eq(LocalDate.of(2026, 12, 21)), any()))
                .thenThrow(new ConflictException("CONFLICT", "No se puede modificar una revision cerrada"));

        mockMvc.perform(put("/api/v1/inspections/10/details/2026-12-21")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "baseVersion": 2,
                                  "changeDescription": "Cambio",
                                  "details": []
                                }
                                """))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("CONFLICT"));
    }

    @Test
    void addIncidentReturns409WhenInspectionIsClosed() throws Exception {
        when(inspectionService.addIncident(eq(10L), any()))
                .thenThrow(new ConflictException("CONFLICT", "No se puede modificar una revision cerrada"));

        mockMvc.perform(post("/api/v1/inspections/10/incidents")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "baseVersion": 2,
                                  "uuid": "55555555-5555-5555-5555-555555555555",
                                  "occurredAt": "2026-12-21T09:00:00Z",
                                  "description": "Falla"
                                }
                                """))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("CONFLICT"));
    }

    @Test
    void saveDetailsReturnsInspectionVersionAndSavedCount() throws Exception {
        when(inspectionService.saveDetails(eq(10L), eq(LocalDate.of(2026, 12, 21)), any()))
                .thenReturn(new UpdateInspectionDetailsResponse(
                        10L, LocalDate.of(2026, 12, 21), 2, 2
                ));

        mockMvc.perform(put("/api/v1/inspections/10/details/2026-12-21")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "baseVersion": 1,
                                  "changeDescription": "Registro del lunes",
                                  "details": [
                                    {"checklistItemId": 1, "result": "GOOD", "comment": null},
                                    {"checklistItemId": 2, "result": "BAD", "comment": "Desgaste"}
                                  ]
                                }
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.inspectionId").value(10))
                .andExpect(jsonPath("$.versionNumber").value(2))
                .andExpect(jsonPath("$.savedDetails").value(2));
    }

    @Test
    void saveDetailsRejectsMissingBaseVersion() throws Exception {
        mockMvc.perform(put("/api/v1/inspections/10/details/2026-12-21")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "changeDescription": "Registro del lunes",
                                  "details": []
                                }
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fieldErrors[0].field").value("baseVersion"));
    }

    @Test
    void addIncidentReturnsCreatedResponseWithAudit() throws Exception {
        Instant occurredAt = Instant.parse("2026-12-21T09:00:00Z");
        when(inspectionService.addIncident(eq(10L), any()))
                .thenReturn(new InspectionService.AddIncidentResult(
                        new IncidentWriteResponse(
                                5L, INCIDENT_UUID, 10L, occurredAt, "Falla",
                                Instant.parse("2026-12-21T09:05:00Z"), 1L, 2
                        ),
                        true
                ));

        mockMvc.perform(post("/api/v1/inspections/10/incidents")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "baseVersion": 1,
                                  "uuid": "55555555-5555-5555-5555-555555555555",
                                  "occurredAt": "2026-12-21T09:00:00Z",
                                  "description": "Falla"
                                }
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.versionNumber").value(2))
                .andExpect(jsonPath("$.recordedByUserId").value(1))
                .andExpect(jsonPath("$.recordedAt").value("2026-12-21T09:05:00Z"));
    }

    @Test
    void getIncidentsReturnsStoredRecords() throws Exception {
        when(inspectionService.getIncidents(10L)).thenReturn(List.of(
                new IncidentResponse(5L, INCIDENT_UUID, Instant.parse("2026-12-21T09:00:00Z"),
                        "Falla", Instant.parse("2026-12-21T09:05:00Z"), 1L)
        ));

        mockMvc.perform(get("/api/v1/inspections/10/incidents"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].recordedByUserId").value(1))
                .andExpect(jsonPath("$[0].recordedAt").value("2026-12-21T09:05:00Z"));
    }

    private InspectionResponse baseResponse() {
        return new InspectionResponse(
                10L, INSPECTION_UUID, LocalDate.of(2026, 12, 21), InspectionStatus.DRAFT,
                1L, 1L, null, 1L, 1L, 1L, 1, null, null
        );
    }
}
