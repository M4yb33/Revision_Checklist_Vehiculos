package com.empresa.vehicleinspection.dto;

import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.security.JwtAuthenticationFilter;
import io.swagger.v3.oas.annotations.media.Schema;

/**
 * Public profile of the authenticated inspector, loaded directly from PostgreSQL.
 *
 * <p>Never includes passwords, BCrypt hashes, or JWT tokens.
 */
@Schema(description = "Perfil del inspector autenticado consultado desde PostgreSQL")
public record UserProfileResponse(
        @Schema(description = "Identificador interno de la cuenta", example = "1")
        Long id,

        @Schema(description = "Cédula ecuatoriana de 10 dígitos", example = "0100000017")
        String identification,

        @Schema(description = "Nombres del inspector", example = "Carlos Andres")
        String firstName,

        @Schema(description = "Apellidos del inspector", example = "Mendoza Paredes")
        String lastName,

        @Schema(description = "Correo electrónico", example = "inspector1@empresa.local")
        String email,

        @Schema(description = "Teléfono de contacto (opcional)", example = "0991112233", nullable = true)
        String phone,

        @Schema(description = "Rol asignado", example = "INSPECTOR")
        UserRole role,

        @Schema(description = "Indica si la cuenta está activa", example = "true")
        boolean active,

        @Schema(description = "Indica si el inspector debe cambiar su contraseña temporal antes de continuar", example = "false")
        boolean mustChangePassword
) {
    /**
     * Builds a profile DTO from a {@link User} entity, safely handling optional null fields.
     */
    public static UserProfileResponse fromUser(User user) {
        return new UserProfileResponse(
                user.getId(),
                user.getNationalId(),
                JwtAuthenticationFilter.joinNonBlank(user.getFirstName(), user.getMiddleName()),
                JwtAuthenticationFilter.joinNonBlank(user.getLastName(), user.getSecondLastName()),
                user.getEmail(),
                user.getPhone(),
                user.getRole(),
                user.getStatus() == RecordStatus.ACTIVE,
                user.isMustChangePassword()
        );
    }
}
