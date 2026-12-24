package com.empresa.vehicleinspection.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;

@Schema(description = "Credenciales de inicio de sesion")
public record LoginRequest(
        @Schema(description = "Nombre de usuario", example = "inspector1")
        @NotBlank(message = "El nombre de usuario es obligatorio")
        String username,

        @Schema(description = "Contrasena en texto plano", example = "Revisor123*")
        @NotBlank(message = "La contrasena es obligatoria")
        String password
) {
}
