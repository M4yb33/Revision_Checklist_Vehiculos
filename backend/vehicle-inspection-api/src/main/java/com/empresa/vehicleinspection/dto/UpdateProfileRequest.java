package com.empresa.vehicleinspection.dto;

import com.empresa.vehicleinspection.validation.ContactPhoneValidator;
import com.fasterxml.jackson.annotation.JsonAnySetter;
import com.fasterxml.jackson.annotation.JsonIgnore;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.util.ArrayList;
import java.util.List;

/**
 * Request payload to update the authenticated inspector's editable contact details.
 *
 * <p>Any unknown or disallowed field (such as {@code id}, {@code identification}, {@code role}, or
 * {@code status}) is captured via {@link JsonAnySetter} and rejected by Bean Validation with
 * HTTP 400.
 */
@Schema(description = "Actualización permitida del perfil del revisor (solo correo y teléfono)")
public class UpdateProfileRequest {

    @Schema(description = "Correo electrónico del revisor", example = "revisor@emapa.gob.ec")
    @NotBlank(message = "El correo electrónico es obligatorio.")
    @Email(message = "Ingresa un correo electrónico válido.")
    @Size(max = 120, message = "El correo electrónico no puede superar 120 caracteres.")
    private String email;

    @Schema(description = "Número telefónico de contacto (opcional: 09XXXXXXXX, +5939XXXXXXXX o E.164)", example = "0991234567", nullable = true)
    @Size(max = 20, message = "El número telefónico no puede superar 20 caracteres.")
    private String phone;

    @JsonIgnore
    @Schema(hidden = true)
    private final List<String> disallowedFields = new ArrayList<>();

    public UpdateProfileRequest() {
    }

    public UpdateProfileRequest(String email, String phone) {
        this.email = email;
        this.phone = phone;
    }

    public String email() {
        return email;
    }

    public String phone() {
        return phone;
    }

    public String getEmail() {
        return email;
    }

    public void setEmail(String email) {
        this.email = email;
    }

    public String getPhone() {
        return phone;
    }

    public void setPhone(String phone) {
        this.phone = phone;
    }

    @JsonAnySetter
    public void captureDisallowedField(String name, Object value) {
        disallowedFields.add(name);
    }

    @JsonIgnore
    @Schema(hidden = true)
    @AssertTrue(message = "Solo se permite modificar el correo electrónico y el teléfono.")
    public boolean isOnlyAllowedFields() {
        return disallowedFields.isEmpty();
    }

    @JsonIgnore
    @Schema(hidden = true)
    @AssertTrue(message = "Ingresa un número telefónico válido (09XXXXXXXX, +5939XXXXXXXX o formato internacional E.164).")
    public boolean isValidPhoneFormat() {
        return ContactPhoneValidator.isValidOptional(phone);
    }
}
