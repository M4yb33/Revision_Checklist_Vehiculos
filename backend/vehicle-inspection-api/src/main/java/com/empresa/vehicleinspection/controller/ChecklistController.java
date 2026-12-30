package com.empresa.vehicleinspection.controller;

import com.empresa.vehicleinspection.dto.response.ChecklistVersionResponse;
import com.empresa.vehicleinspection.service.ChecklistVersionService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.responses.ApiResponses;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/v1/checklist")
@Tag(name = "Checklist", description = "Consulta de estructura e historial de versiones del checklist")
@SecurityRequirement(name = "bearerAuth")
public class ChecklistController {

    private final ChecklistVersionService checklistVersionService;

    public ChecklistController(ChecklistVersionService checklistVersionService) {
        this.checklistVersionService = checklistVersionService;
    }

    @GetMapping("/items")
    @Operation(
            summary = "Consultar el checklist vigente",
            description = "Devuelve los ítems activos de la versión vigente. Las versiones históricas se conservan."
    )
    @ApiResponses({
            @ApiResponse(responseCode = "200", description = "Estructura vigente"),
            @ApiResponse(responseCode = "401", description = "Autenticación requerida"),
            @ApiResponse(responseCode = "403", description = "Rol sin autorización"),
            @ApiResponse(responseCode = "404", description = "No existe una versión del checklist"),
            @ApiResponse(responseCode = "500", description = "Error interno")
    })
    public ChecklistVersionResponse getCurrentVersion() {
        return checklistVersionService.getCurrentVersion();
    }

    @GetMapping("/versions")
    @Operation(
            summary = "Listar versiones del checklist",
            description = "Devuelve el historial ordenado por número, incluyendo los ítems de cada snapshot."
    )
    @ApiResponses({
            @ApiResponse(responseCode = "200", description = "Historial de versiones"),
            @ApiResponse(responseCode = "401", description = "Autenticación requerida"),
            @ApiResponse(responseCode = "403", description = "Rol sin autorización"),
            @ApiResponse(responseCode = "500", description = "Error interno")
    })
    public List<ChecklistVersionResponse> getVersions() {
        return checklistVersionService.getVersions();
    }

    @GetMapping("/versions/{versionNumber}")
    @Operation(
            summary = "Consultar una versión histórica",
            description = "Devuelve la estructura inmutable de una versión concreta del checklist. "
                    + "versionNumber debe ser un entero positivo."
    )
    @ApiResponses({
            @ApiResponse(responseCode = "200", description = "Snapshot solicitado"),
            @ApiResponse(responseCode = "400", description = "Número de versión inválido"),
            @ApiResponse(responseCode = "401", description = "Autenticación requerida"),
            @ApiResponse(responseCode = "403", description = "Rol sin autorización"),
            @ApiResponse(responseCode = "404", description = "Versión no encontrada"),
            @ApiResponse(responseCode = "500", description = "Error interno")
    })
    public ChecklistVersionResponse getVersion(
            @Parameter(description = "Positive checklist version number", example = "1")
            @PathVariable Integer versionNumber
    ) {
        return checklistVersionService.getVersion(versionNumber);
    }
}
