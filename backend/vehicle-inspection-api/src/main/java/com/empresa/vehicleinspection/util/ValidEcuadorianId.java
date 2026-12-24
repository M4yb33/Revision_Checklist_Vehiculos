package com.empresa.vehicleinspection.util;

import jakarta.validation.Constraint;
import jakarta.validation.Payload;

import java.lang.annotation.Documented;
import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;

/**
 * Bean Validation constraint that requires a mathematically valid Ecuadorian national ID.
 *
 * <p>Null or blank values are left to {@code @NotBlank} to avoid duplicate field errors.
 */
@Documented
@Constraint(validatedBy = EcuadorianIdConstraintValidator.class)
@Target({ElementType.FIELD, ElementType.PARAMETER, ElementType.RECORD_COMPONENT})
@Retention(RetentionPolicy.RUNTIME)
public @interface ValidEcuadorianId {

    String message() default "La cédula ingresada no es válida.";

    Class<?>[] groups() default {};

    Class<? extends Payload>[] payload() default {};
}
