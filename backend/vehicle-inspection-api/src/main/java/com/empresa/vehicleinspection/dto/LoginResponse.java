package com.empresa.vehicleinspection.dto;

import io.swagger.v3.oas.annotations.media.Schema;

/**
 * Login response containing a 12-hour JWT access token and the inspector profile.
 */
@Schema(description = "Respuesta de inicio de sesión con token JWT")
public record LoginResponse(
                @Schema(description = "Token JWT firmado") String accessToken,

                @Schema(description = "Tipo de token", example = "Bearer") String tokenType,

                @Schema(description = "Vigencia del token en segundos (12 horas)", example = "43200") long expiresIn,

                @Schema(description = "Perfil del inspector autenticado") UserProfileResponse user) {
}
