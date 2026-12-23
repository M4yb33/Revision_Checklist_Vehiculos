package com.empresa.vehicleinspection.security;

import com.empresa.vehicleinspection.entity.RolUsuario;

public record CurrentUser(
        Long idUsu,
        String loginUsu,
        String nombreCompleto,
        RolUsuario rolUsu
) {
}
