package com.empresa.vehicleinspection.security;

import com.empresa.vehicleinspection.exception.UnauthorizedException;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

@Component
@Profile("!dev")
public class UnauthenticatedCurrentUserProvider implements CurrentUserProvider {

    @Override
    public CurrentUser getCurrentUser() {
        throw new UnauthorizedException("Autenticacion requerida.");
    }
}
