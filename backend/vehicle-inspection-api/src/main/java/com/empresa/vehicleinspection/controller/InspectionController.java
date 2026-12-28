package com.empresa.vehicleinspection.controller;

import com.empresa.vehicleinspection.dto.request.CreateInspectionRequest;
import com.empresa.vehicleinspection.dto.response.InspectionResponse;
import com.empresa.vehicleinspection.entity.InspectionStatus;
import com.empresa.vehicleinspection.service.InspectionService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.responses.ApiResponses;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.List;

@RestController
@RequestMapping("/api/v1/inspections")
@Tag(name = "Inspections", description = "Creacion y consulta de hojas de revision semanal")
@SecurityRequirement(name = "bearerAuth")
public class InspectionController {

    private final InspectionService inspectionService;

    public InspectionController(InspectionService inspectionService) {
        this.inspectionService = inspectionService;
    }

    @PostMapping
    @Operation(
            summary = "Crear hoja de revision semanal",
            description = "Crea una revision en estado DRAFT o NOT_PERFORMED. Si se reenvia el mismo uuid con el mismo payload, devuelve la revision existente sin duplicarla."
    )
    @ApiResponses({
            @ApiResponse(responseCode = "201", description = "Revision creada"),
            @ApiResponse(responseCode = "200", description = "Revision existente para el mismo uuid y payload"),
            @ApiResponse(responseCode = "400", description = "Datos invalidos o weekStartDate no es lunes"),
            @ApiResponse(responseCode = "401", description = "Autenticacion requerida"),
            @ApiResponse(responseCode = "404", description = "FK inexistente"),
            @ApiResponse(responseCode = "409", description = "El uuid se reutilizo con otro payload o ya existe una hoja para vehiculo y semana")
    })
    public ResponseEntity<InspectionResponse> create(@Valid @RequestBody CreateInspectionRequest request) {
        InspectionService.CreateInspectionResult result = inspectionService.create(request);
        HttpStatus status = result.created() ? HttpStatus.CREATED : HttpStatus.OK;
        return ResponseEntity.status(status).body(result.response());
    }

    @GetMapping
    @Operation(summary = "Listar revisiones", description = "Lista todas las hojas aplicando filtros opcionales.")
    @ApiResponses({
            @ApiResponse(responseCode = "200", description = "Lista de revisiones"),
            @ApiResponse(responseCode = "400", description = "Parametros invalidos"),
            @ApiResponse(responseCode = "401", description = "Autenticacion requerida")
    })
    public List<InspectionResponse> list(
            @Parameter(description = "ID del vehiculo") @RequestParam(required = false) Long vehicleId,
            @Parameter(description = "ID del inspector") @RequestParam(required = false) Long inspectorId,
            @Parameter(description = "Estado de la revision") @RequestParam(required = false) InspectionStatus status,
            @Parameter(description = "Fecha minima de inicio de semana (YYYY-MM-DD)")
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @Parameter(description = "Fecha maxima de inicio de semana (YYYY-MM-DD)")
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to
    ) {
        return inspectionService.list(vehicleId, inspectorId, status, from, to);
    }

    @GetMapping("/{id}")
    @Operation(summary = "Ver revision completa", description = "Devuelve la hoja junto con sus detalles y novedades.")
    @ApiResponses({
            @ApiResponse(responseCode = "200", description = "Revision completa"),
            @ApiResponse(responseCode = "400", description = "ID invalido"),
            @ApiResponse(responseCode = "401", description = "Autenticacion requerida"),
            @ApiResponse(responseCode = "404", description = "Revision no encontrada")
    })
    public InspectionResponse getById(@PathVariable Long id) {
        return inspectionService.getById(id);
    }
}
