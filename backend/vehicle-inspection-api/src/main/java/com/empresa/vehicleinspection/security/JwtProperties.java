package com.empresa.vehicleinspection.security;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.nio.charset.StandardCharsets;

/**
 * JWT configuration properties bound from {@code app.jwt.*}.
 */
@ConfigurationProperties(prefix = "app.jwt")
public class JwtProperties {

    private static final int MIN_SECRET_BYTES = 32;

    private String secret;
    private long expirationSeconds = 43200L;

    public String getSecret() {
        return secret;
    }

    public void setSecret(String secret) {
        this.secret = secret;
    }

    public long getExpirationSeconds() {
        return expirationSeconds;
    }

    public void setExpirationSeconds(long expirationSeconds) {
        this.expirationSeconds = expirationSeconds;
    }

    /**
     * Validates and returns the UTF-8 secret bytes, requiring at least 32 bytes (256 bits) for HS256.
     *
     * @return secret key bytes ready for HS256 signing
     * @throws IllegalStateException if {@code JWT_SECRET} is missing or too short
     */
    public byte[] getValidatedSecretBytes() {
        if (secret == null || secret.isBlank()) {
            throw new IllegalStateException("JWT_SECRET must be configured.");
        }
        byte[] bytes = secret.getBytes(StandardCharsets.UTF_8);
        if (bytes.length < MIN_SECRET_BYTES) {
            throw new IllegalStateException("JWT_SECRET must be at least 32 bytes for HS256.");
        }
        return bytes;
    }
}
