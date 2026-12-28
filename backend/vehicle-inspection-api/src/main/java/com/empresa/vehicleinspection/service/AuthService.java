package com.empresa.vehicleinspection.service;

import com.empresa.vehicleinspection.dto.ChangePasswordRequest;
import com.empresa.vehicleinspection.dto.LoginRequest;
import com.empresa.vehicleinspection.dto.LoginResponse;
import com.empresa.vehicleinspection.dto.UpdateProfileRequest;
import com.empresa.vehicleinspection.dto.UserProfileResponse;
import com.empresa.vehicleinspection.entity.RecordStatus;
import com.empresa.vehicleinspection.entity.User;
import com.empresa.vehicleinspection.entity.UserRole;
import com.empresa.vehicleinspection.exception.BadRequestException;
import com.empresa.vehicleinspection.exception.ConflictException;
import com.empresa.vehicleinspection.exception.ForbiddenException;
import com.empresa.vehicleinspection.exception.UnauthorizedException;
import com.empresa.vehicleinspection.repository.UserRepository;
import com.empresa.vehicleinspection.security.CurrentUser;
import com.empresa.vehicleinspection.security.CurrentUserProvider;
import com.empresa.vehicleinspection.security.JwtTokenService;
import com.empresa.vehicleinspection.util.EcuadorianIdValidator;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Locale;

/**
 * Handles JWT authentication and loads the authenticated inspector profile.
 *
 * <p>Only active accounts with the {@link UserRole#INSPECTOR} role can log in using a valid
 * Ecuadorian ID.
 */
@Service
public class AuthService {

    private static final String TOKEN_TYPE = "Bearer";
    private static final int MIN_PASSWORD_LENGTH = 8;
    private static final int MAX_PASSWORD_LENGTH = 72;
    private static final String INVALID_CEDULA_MESSAGE = "La cédula ingresada no es válida.";
    private static final String INVALID_CREDENTIALS_MESSAGE = "Credenciales inválidas.";
    private static final String ACCESS_DENIED_MESSAGE = "No se puede acceder con estas credenciales.";
    private static final String INVALID_SESSION_MESSAGE = "Sesión no válida o expirada.";
    private static final String INVALID_CURRENT_PASSWORD_MESSAGE = "La contraseña actual es incorrecta.";
    private static final String INVALID_NEW_PASSWORD_MESSAGE =
            "La nueva contraseña debe tener entre 8 y 72 caracteres, sin espacios, e incluir mayúsculas, minúsculas y al menos un número.";
    private static final String SAME_PASSWORD_MESSAGE =
            "La nueva contraseña debe ser diferente a la contraseña actual.";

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

    /**
     * Logs in an inspector using an Ecuadorian ID and a BCrypt password.
     *
     * <p>To prevent account enumeration, unregistered IDs, wrong passwords, and inactive accounts
     * all return HTTP 401 with the same generic message.
     *
     * @param request login credentials sent by the client
     * @return a 12-hour JWT token and the inspector profile
     * @throws BadRequestException if the ID fails the Modulo 10 check
     * @throws UnauthorizedException if the account does not exist, the password is wrong, or the account is inactive
     * @throws ForbiddenException if the account does not have the {@link UserRole#INSPECTOR} role
     */
    @Transactional(readOnly = true)
    public LoginResponse login(LoginRequest request) {
        if (!EcuadorianIdValidator.isValid(request.identification())) {
            throw new BadRequestException("VALIDATION_ERROR", INVALID_CEDULA_MESSAGE);
        }

        User user = userRepository.findByNationalId(request.identification())
                .orElseThrow(() -> new UnauthorizedException(INVALID_CREDENTIALS_MESSAGE));

        // Check the password first so wrong passwords never reveal if an account exists or its role.
        if (!passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            throw new UnauthorizedException(INVALID_CREDENTIALS_MESSAGE);
        }

        if (user.getStatus() != RecordStatus.ACTIVE) {
            throw new UnauthorizedException(INVALID_CREDENTIALS_MESSAGE);
        }

        if (user.getRole() != UserRole.INSPECTOR) {
            throw new ForbiddenException(ACCESS_DENIED_MESSAGE);
        }

        String accessToken = jwtTokenService.generateToken(user);
        return new LoginResponse(
                accessToken,
                TOKEN_TYPE,
                jwtTokenService.getExpirationSeconds(),
                UserProfileResponse.fromUser(user)
        );
    }

    /**
     * Loads the current profile of the logged-in inspector from PostgreSQL.
     *
     * @return up-to-date profile without sensitive fields
     * @throws UnauthorizedException if the session is invalid, or the account was deleted or deactivated
     * @throws ForbiddenException if the account no longer has the {@link UserRole#INSPECTOR} role
     */
    @Transactional(readOnly = true)
    public UserProfileResponse getAuthenticatedProfile() {
        CurrentUser currentUser = currentUserProvider.getCurrentUser();
        User user = userRepository.findById(currentUser.id())
                .orElseThrow(() -> new UnauthorizedException(INVALID_SESSION_MESSAGE));

        if (user.getStatus() != RecordStatus.ACTIVE) {
            throw new UnauthorizedException(INVALID_SESSION_MESSAGE);
        }

        if (user.getRole() != UserRole.INSPECTOR) {
            throw new ForbiddenException(ACCESS_DENIED_MESSAGE);
        }

        return UserProfileResponse.fromUser(user);
    }

    /**
     * Updates only the authenticated inspector's email and optional phone number in PostgreSQL.
     *
     * <p>Rejects duplicate emails belonging to another account with HTTP 409 and never modifies
     * identification, role, status, password hash, or account ID.
     *
     * @param request validated contact update payload
     * @return updated inspector profile
     * @throws ConflictException if another account already uses the requested email
     * @throws UnauthorizedException if the session is invalid or the account is inactive
     * @throws ForbiddenException if the account does not have the {@link UserRole#INSPECTOR} role
     */
    @Transactional
    public UserProfileResponse updateAuthenticatedProfile(UpdateProfileRequest request) {
        CurrentUser currentUser = currentUserProvider.getCurrentUser();
        User user = userRepository.findById(currentUser.id())
                .orElseThrow(() -> new UnauthorizedException(INVALID_SESSION_MESSAGE));

        if (user.getStatus() != RecordStatus.ACTIVE) {
            throw new UnauthorizedException(INVALID_SESSION_MESSAGE);
        }

        if (user.getRole() != UserRole.INSPECTOR) {
            throw new ForbiddenException(ACCESS_DENIED_MESSAGE);
        }

        String normalizedEmail = request.email().trim().toLowerCase(Locale.ROOT);
        if (userRepository.existsByEmailIgnoreCaseAndIdNot(normalizedEmail, user.getId())) {
            throw new ConflictException(
                    "CONFLICT",
                    "El correo electrónico ya está registrado en otra cuenta."
            );
        }

        String normalizedPhone = (request.phone() == null || request.phone().isBlank())
                ? null
                : request.phone().trim();

        user.setEmail(normalizedEmail);
        user.setPhone(normalizedPhone);
        User saved = userRepository.save(user);

        return UserProfileResponse.fromUser(saved);
    }

    /**
     * Changes the authenticated inspector's password and clears the mandatory first-login flag.
     *
     * <p>Issues a fresh 12-hour JWT with the updated profile so the client can continue without
     * requiring a second login or refresh tokens.
     *
     * @param request current and new passwords provided by the inspector
     * @return fresh JWT token and updated profile with {@code mustChangePassword = false}
     * @throws BadRequestException if the current password is wrong, the new password fails policy,
     *                             or the new password matches the current password
     * @throws UnauthorizedException if the session is invalid or the account is inactive
     * @throws ForbiddenException if the account does not have the {@link UserRole#INSPECTOR} role
     */
    @Transactional
    public LoginResponse changePassword(ChangePasswordRequest request) {
        CurrentUser currentUser = currentUserProvider.getCurrentUser();
        User user = userRepository.findById(currentUser.id())
                .orElseThrow(() -> new UnauthorizedException(INVALID_SESSION_MESSAGE));

        if (user.getStatus() != RecordStatus.ACTIVE) {
            throw new UnauthorizedException(INVALID_SESSION_MESSAGE);
        }

        if (user.getRole() != UserRole.INSPECTOR) {
            throw new ForbiddenException(ACCESS_DENIED_MESSAGE);
        }

        if (!passwordEncoder.matches(request.currentPassword(), user.getPasswordHash())) {
            throw new BadRequestException("INVALID_CURRENT_PASSWORD", INVALID_CURRENT_PASSWORD_MESSAGE);
        }

        if (!isValidNewPassword(request.newPassword())) {
            throw new BadRequestException("VALIDATION_ERROR", INVALID_NEW_PASSWORD_MESSAGE);
        }

        if (passwordEncoder.matches(request.newPassword(), user.getPasswordHash())) {
            throw new BadRequestException("VALIDATION_ERROR", SAME_PASSWORD_MESSAGE);
        }

        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        user.setMustChangePassword(false);
        User saved = userRepository.save(user);

        String accessToken = jwtTokenService.generateToken(saved);
        return new LoginResponse(
                accessToken,
                TOKEN_TYPE,
                jwtTokenService.getExpirationSeconds(),
                UserProfileResponse.fromUser(saved)
        );
    }

    /**
     * Checks that a new password is 8 to 72 characters long, contains no whitespace, and includes
     * at least one uppercase letter, one lowercase letter, and one digit.
     */
    private boolean isValidNewPassword(String password) {
        if (password == null
                || password.length() < MIN_PASSWORD_LENGTH
                || password.length() > MAX_PASSWORD_LENGTH) {
            return false;
        }

        boolean hasUpper = false;
        boolean hasLower = false;
        boolean hasDigit = false;

        for (int i = 0; i < password.length(); i++) {
            char ch = password.charAt(i);
            if (Character.isWhitespace(ch)) {
                return false;
            }
            if (Character.isUpperCase(ch)) {
                hasUpper = true;
            } else if (Character.isLowerCase(ch)) {
                hasLower = true;
            } else if (Character.isDigit(ch)) {
                hasDigit = true;
            }
        }

        return hasUpper && hasLower && hasDigit;
    }
}
