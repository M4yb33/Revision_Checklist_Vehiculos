package com.empresa.vehicleinspection.controller;

import com.empresa.vehicleinspection.dto.response.ChecklistItemResponse;
import com.empresa.vehicleinspection.dto.response.ChecklistVersionResponse;
import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.exception.BadRequestException;
import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.security.JwtTokenService;
import com.empresa.vehicleinspection.security.SecurityErrorResponseWriter;
import com.empresa.vehicleinspection.service.ChecklistVersionService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.util.List;

import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = ChecklistController.class)
@AutoConfigureMockMvc(addFilters = false)
@ActiveProfiles("test")
class ChecklistControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private ChecklistVersionService checklistVersionService;

    @MockitoBean
    private JwtTokenService jwtTokenService;

    @MockitoBean
    private UserRepository userRepository;

    @MockitoBean
    private SecurityErrorResponseWriter securityErrorResponseWriter;

    @Test
    void getCurrentChecklistReturnsVersionAndItems() throws Exception {
        when(checklistVersionService.getCurrentVersion()).thenReturn(version(2, "Luces actualizadas"));

        mockMvc.perform(get("/api/v1/checklist/items"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.versionNumber").value(2))
                .andExpect(jsonPath("$.changeDescription").value("Luces actualizadas"))
                .andExpect(jsonPath("$.items[0].itemNumber").value(1))
                .andExpect(jsonPath("$.items[0].status").value("ACTIVE"));
    }

    @Test
    void getHistoricalChecklistReturnsRequestedSnapshot() throws Exception {
        when(checklistVersionService.getVersion(1)).thenReturn(version(1, "Carga inicial del checklist"));

        mockMvc.perform(get("/api/v1/checklist/versions/1"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.versionNumber").value(1))
                .andExpect(jsonPath("$.items[0].description").value("Limpieza"));
    }

    @Test
    void getChecklistVersionsReturnsHistoryInOrder() throws Exception {
        when(checklistVersionService.getVersions()).thenReturn(List.of(
                version(1, "Carga inicial del checklist"),
                version(2, "Luces actualizadas")
        ));

        mockMvc.perform(get("/api/v1/checklist/versions"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].versionNumber").value(1))
                .andExpect(jsonPath("$[1].versionNumber").value(2));
    }

    @Test
    void getVersionReturnsBadRequestForZeroOrNegativeNumbers() throws Exception {
        when(checklistVersionService.getVersion(0))
                .thenThrow(new BadRequestException("INVALID_PARAMETER", "El numero de version debe ser un entero positivo"));
        when(checklistVersionService.getVersion(-1))
                .thenThrow(new BadRequestException("INVALID_PARAMETER", "El numero de version debe ser un entero positivo"));

        mockMvc.perform(get("/api/v1/checklist/versions/0"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_PARAMETER"));

        mockMvc.perform(get("/api/v1/checklist/versions/-1"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_PARAMETER"));
    }

    @Test
    void getVersionReturnsBadRequestForNonNumericNumber() throws Exception {
        mockMvc.perform(get("/api/v1/checklist/versions/not-a-number"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_PARAMETER"));

        verify(checklistVersionService, org.mockito.Mockito.never()).getVersion(org.mockito.ArgumentMatchers.any());
    }

    private ChecklistVersionResponse version(int number, String description) {
        return new ChecklistVersionResponse(
                (long) number,
                number,
                Instant.parse("2026-12-24T14:00:00Z"),
                null,
                description,
                List.of(new ChecklistItemResponse(1L, 1, "Limpieza", RecordStatus.ACTIVE))
        );
    }
}
