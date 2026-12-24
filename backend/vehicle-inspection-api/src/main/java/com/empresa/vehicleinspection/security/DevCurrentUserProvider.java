package com.empresa.vehicleinspection.security;

import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.exception.UnauthorizedException;
import com.empresa.vehicleinspection.repository.UserRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

import java.util.Objects;
import java.util.stream.Collectors;
import java.util.stream.Stream;

@Component
@Profile("dev")
public class DevCurrentUserProvider implements CurrentUserProvider {

    private final UserRepository userRepository;
    private final String devLogin;

    public DevCurrentUserProvider(
            UserRepository userRepository,
            @Value("${app.dev-auth.login:inspector1}") String devLogin
    ) {
        this.userRepository = userRepository;
        this.devLogin = devLogin;
    }

    @Override
    public CurrentUser getCurrentUser() {
        User user = userRepository.findByUsername(devLogin)
                .filter(u -> u.getStatus() == RecordStatus.ACTIVE)
                .orElseThrow(() -> new UnauthorizedException("Usuario de prueba no disponible."));

        return new CurrentUser(
                user.getId(),
                user.getUsername(),
                buildFullName(user),
                user.getRole()
        );
    }

    private String buildFullName(User user) {
        return Stream.of(
                        user.getFirstName(),
                        user.getMiddleName(),
                        user.getLastName(),
                        user.getSecondLastName()
                )
                .filter(Objects::nonNull)
                .map(String::trim)
                .filter(part -> !part.isEmpty())
                .collect(Collectors.joining(" "));
    }
}
