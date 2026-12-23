package com.empresa.vehicleinspection.security;

import com.empresa.vehicleinspection.entity.EstadoGeneral;
import com.empresa.vehicleinspection.entity.Usuario;
import com.empresa.vehicleinspection.exception.UnauthorizedException;
import com.empresa.vehicleinspection.repository.UsuarioRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

import java.util.Objects;
import java.util.stream.Collectors;
import java.util.stream.Stream;

@Component
@Profile("dev")
public class DevCurrentUserProvider implements CurrentUserProvider {

    private final UsuarioRepository usuarioRepository;
    private final String devLogin;

    public DevCurrentUserProvider(
            UsuarioRepository usuarioRepository,
            @Value("${app.dev-auth.login:revisor1}") String devLogin
    ) {
        this.usuarioRepository = usuarioRepository;
        this.devLogin = devLogin;
    }

    @Override
    public CurrentUser getCurrentUser() {
        Usuario usuario = usuarioRepository.findByLoginUsu(devLogin)
                .filter(u -> u.getEstUsu() == EstadoGeneral.ACTIVO)
                .orElseThrow(() -> new UnauthorizedException("Usuario de prueba no disponible."));

        return new CurrentUser(
                usuario.getIdUsu(),
                usuario.getLoginUsu(),
                buildFullName(usuario),
                usuario.getRolUsu()
        );
    }

    private String buildFullName(Usuario usuario) {
        return Stream.of(
                        usuario.getNom1Usu(),
                        usuario.getNom2Usu(),
                        usuario.getApe1Usu(),
                        usuario.getApe2Usu()
                )
                .filter(Objects::nonNull)
                .map(String::trim)
                .filter(part -> !part.isEmpty())
                .collect(Collectors.joining(" "));
    }
}
