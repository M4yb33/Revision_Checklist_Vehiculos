package com.empresa.vehicleinspection.security;

import com.empresa.vehicleinspection.entity.UserRole;

public record CurrentUser(
        Long id,
        String username,
        String fullName,
        UserRole role
) {
}
