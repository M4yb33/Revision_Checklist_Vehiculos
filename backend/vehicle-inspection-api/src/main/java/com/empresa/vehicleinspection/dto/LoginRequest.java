package com.empresa.vehicleinspection.dto;

import com.empresa.vehicleinspection.util.ValidEcuadorianId;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;

/**
 * Login request payload with an Ecuadorian ID and password.
 *
 * <p>The {@code password} field is marked write-only in OpenAPI with no example value so test
 * passwords are never shown in Swagger UI.
 */
@Schema(description = "Credenciales de inicio de sesión con cédula ecuatoriana")
public record LoginRequest(
        @Schema(description = "Cédula ecuatoriana de 10 dígitos", example = "0100000017")
        @NotBlank(message = "La cédula es obligatoria.")
        @ValidEcuadorianId
        String identification,

        @Schema(description = "Contraseña de acceso", accessMode = Schema.AccessMode.WRITE_ONLY)
        @NotBlank(message = "La contraseña es obligatoria.")
        String password
) {
}
