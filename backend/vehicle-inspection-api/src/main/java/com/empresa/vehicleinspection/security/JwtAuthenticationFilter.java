package com.empresa.vehicleinspection.security;

import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.exception.UnauthorizedException;
import com.empresa.vehicleinspection.repository.UserRepository;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.List;
import java.util.Objects;
import java.util.Optional;
import java.util.stream.Collectors;
import java.util.stream.Stream;

/**
 * Bearer JWT authentication filter that runs once per HTTP request.
 *
 * <p>Validates the token signature and expiration, then checks PostgreSQL to confirm the account
 * still exists, is active ({@code 401} if deactivated or deleted), and has the
 * {@link UserRole#INSPECTOR} role ({@code 403}).
 */
@Component
public class JwtAuthenticationFilter extends OncePerRequestFilter {

    private static final String BEARER_PREFIX = "Bearer ";
    private static final String INVALID_SESSION_MESSAGE = "Sesión no válida o expirada.";
    private static final String ACCESS_DENIED_MESSAGE = "No se puede acceder con estas credenciales.";
    private static final String PASSWORD_CHANGE_REQUIRED_CODE = "PASSWORD_CHANGE_REQUIRED";
    private static final String PASSWORD_CHANGE_REQUIRED_MESSAGE = "Debes cambiar tu contraseña temporal antes de continuar.";

    private final JwtTokenService jwtTokenService;
    private final UserRepository userRepository;
    private final SecurityErrorResponseWriter errorResponseWriter;

    public JwtAuthenticationFilter(
            JwtTokenService jwtTokenService,
            UserRepository userRepository,
            SecurityErrorResponseWriter errorResponseWriter
    ) {
        this.jwtTokenService = jwtTokenService;
        this.userRepository = userRepository;
        this.errorResponseWriter = errorResponseWriter;
    }

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain
    ) throws ServletException, IOException {
        String authHeader = request.getHeader(HttpHeaders.AUTHORIZATION);
        if (authHeader == null || !authHeader.startsWith(BEARER_PREFIX)) {
            filterChain.doFilter(request, response);
            return;
        }

        String token = authHeader.substring(BEARER_PREFIX.length()).trim();
        if (token.isEmpty()) {
            errorResponseWriter.write(request, response, HttpStatus.UNAUTHORIZED, "UNAUTHORIZED", INVALID_SESSION_MESSAGE);
            return;
        }

        JwtTokenService.JwtClaims claims;
        try {
            claims = jwtTokenService.parseToken(token);
        } catch (UnauthorizedException ex) {
            errorResponseWriter.write(request, response, HttpStatus.UNAUTHORIZED, "UNAUTHORIZED", INVALID_SESSION_MESSAGE);
            return;
        }

        Optional<User> userOpt = userRepository.findByNationalId(claims.identification());
        if (userOpt.isEmpty() || userOpt.get().getStatus() != RecordStatus.ACTIVE) {
            errorResponseWriter.write(request, response, HttpStatus.UNAUTHORIZED, "UNAUTHORIZED", INVALID_SESSION_MESSAGE);
            return;
        }

        User user = userOpt.get();
        if (user.getRole() != UserRole.INSPECTOR) {
            errorResponseWriter.write(request, response, HttpStatus.FORBIDDEN, "FORBIDDEN", ACCESS_DENIED_MESSAGE);
            return;
        }

        if (user.isMustChangePassword() && !isAllowedDuringPasswordChange(request)) {
            errorResponseWriter.write(
                    request,
                    response,
                    HttpStatus.FORBIDDEN,
                    PASSWORD_CHANGE_REQUIRED_CODE,
                    PASSWORD_CHANGE_REQUIRED_MESSAGE
            );
            return;
        }

        CurrentUser currentUser = new CurrentUser(
                user.getId(),
                user.getNationalId(),
                buildFullName(user),
                user.getRole()
        );

        UsernamePasswordAuthenticationToken authentication = new UsernamePasswordAuthenticationToken(
                currentUser,
                null,
                List.of(new SimpleGrantedAuthority("ROLE_" + user.getRole().name()))
        );
        SecurityContextHolder.getContext().setAuthentication(authentication);

        filterChain.doFilter(request, response);
    }

    /**
     * Allows only profile lookup, password change, and public login while a temporary password
     * change is still pending.
     */
    private boolean isAllowedDuringPasswordChange(HttpServletRequest request) {
        String path = request.getRequestURI();
        String method = request.getMethod();
        return ("GET".equalsIgnoreCase(method) && "/api/v1/auth/me".equals(path))
                || ("POST".equalsIgnoreCase(method) && "/api/v1/auth/change-password".equals(path))
                || ("POST".equalsIgnoreCase(method) && "/api/v1/auth/login".equals(path));
    }

    /**
     * Builds the user's full name while skipping optional null or blank parts.
     */
    public static String buildFullName(User user) {
        return joinNonBlank(
                user.getFirstName(),
                user.getMiddleName(),
                user.getLastName(),
                user.getSecondLastName()
        );
    }

    /**
     * Joins non-null, non-blank strings with a single space.
     */
    public static String joinNonBlank(String... parts) {
        return Stream.of(parts)
                .filter(Objects::nonNull)
                .map(String::trim)
                .filter(part -> !part.isEmpty())
                .collect(Collectors.joining(" "));
    }
}
