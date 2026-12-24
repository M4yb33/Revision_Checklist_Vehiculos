package com.empresa.vehicleinspection.util;

import jakarta.validation.ConstraintValidator;
import jakarta.validation.ConstraintValidatorContext;

/**
 * Bean Validation adapter that delegates to {@link EcuadorianIdValidator}.
 */
public class EcuadorianIdConstraintValidator implements ConstraintValidator<ValidEcuadorianId, String> {

    @Override
    public boolean isValid(String value, ConstraintValidatorContext context) {
        if (value == null || value.isBlank()) {
            return true;
        }
        return EcuadorianIdValidator.isValid(value);
    }
}
