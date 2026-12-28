package com.empresa.vehicleinspection.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;

/**
 * Request payload to update the authenticated inspector's password.
 *
 * <p>Both password fields are marked write-only in OpenAPI with no example values so credentials
 * are never exposed in Swagger UI.
 */
@Schema(description = "Solicitud de cambio de contraseña del inspector autenticado")
public record ChangePasswordRequest(
        @Schema(description = "Contraseña actual o temporal", accessMode = Schema.AccessMode.WRITE_ONLY)
        @NotBlank(message = "La contraseña actual es obligatoria.")
        String currentPassword,

        @Schema(description = "Nueva contraseña segura", accessMode = Schema.AccessMode.WRITE_ONLY)
        @NotBlank(message = "La nueva contraseña es obligatoria.")
        String newPassword
) {
}
