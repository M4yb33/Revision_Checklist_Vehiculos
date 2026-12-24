package com.empresa.vehicleinspection.dto;

import com.empresa.vehicleinspection.security.CurrentUser;
import io.swagger.v3.oas.annotations.media.Schema;

@Schema(description = "Respuesta de inicio de sesion con token JWT")
public record LoginResponse(
        @Schema(description = "Token JWT firmado")
        String accessToken,

        @Schema(description = "Tipo de token", example = "Bearer")
        String tokenType,

        @Schema(description = "Vigencia del token en segundos (12 horas)", example = "43200")
        long expiresIn,

        @Schema(description = "Datos del usuario autenticado")
        CurrentUser user
) {
}
