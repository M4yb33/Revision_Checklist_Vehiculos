package com.empresa.vehicleinspection.service;

import com.empresa.vehicleinspection.dto.LoginRequest;
import com.empresa.vehicleinspection.dto.LoginResponse;
import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.exception.ForbiddenException;
import com.empresa.vehicleinspection.exception.UnauthorizedException;
import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.security.CurrentUser;
import com.empresa.vehicleinspection.security.CurrentUserProvider;
import com.empresa.vehicleinspection.security.JwtAuthenticationFilter;
import com.empresa.vehicleinspection.security.JwtTokenService;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuthService {

    private static final String TOKEN_TYPE = "Bearer";

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtTokenService jwtTokenService;
    private final CurrentUserProvider currentUserProvider;

    public AuthService(
            UserRepository userRepository,
            PasswordEncoder passwordEncoder,
            JwtTokenService jwtTokenService,
            CurrentUserProvider currentUserProvider
    ) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtTokenService = jwtTokenService;
        this.currentUserProvider = currentUserProvider;
    }

    @Transactional(readOnly = true)
    public LoginResponse login(LoginRequest request) {
        User user = userRepository.findByUsername(request.username().trim())
                .orElseThrow(() -> new UnauthorizedException("Credenciales invalidas."));

        if (!passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            throw new UnauthorizedException("Credenciales invalidas.");
        }

        if (user.getStatus() != RecordStatus.ACTIVE) {
            throw new ForbiddenException("El usuario se encuentra inactivo.");
        }

        String accessToken = jwtTokenService.generateToken(user);
        CurrentUser currentUser = new CurrentUser(
                user.getId(),
                user.getUsername(),
                JwtAuthenticationFilter.buildFullName(user),
                user.getRole()
        );

        return new LoginResponse(
                accessToken,
                TOKEN_TYPE,
                jwtTokenService.getExpirationSeconds(),
                currentUser
        );
    }

    public CurrentUser getCurrentUser() {
        return currentUserProvider.getCurrentUser();
    }
}
