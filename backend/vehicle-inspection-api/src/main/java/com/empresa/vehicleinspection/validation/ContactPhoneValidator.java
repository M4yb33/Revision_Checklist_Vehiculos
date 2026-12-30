package com.empresa.vehicleinspection.validation;

import java.util.regex.Pattern;

/**
 * Validates and normalizes contact phone numbers with rules shared with Flutter:
 * <ul>
 *   <li>Ecuadorian local mobile: {@code 09XXXXXXXX} (10 digits)</li>
 *   <li>Ecuadorian international mobile: {@code +5939XXXXXXXX}</li>
 *   <li>Other international numbers: E.164 {@code +[1-9][0-9]{7,14}}</li>
 * </ul>
 */
public final class ContactPhoneValidator {

    private static final Pattern ALLOWED_RAW_CHARS = Pattern.compile("^\\+?[0-9\\s()\\-]+$");
    private static final Pattern ECUADOR_LOCAL_MOBILE = Pattern.compile("^09\\d{8}$");
    private static final Pattern ECUADOR_INTL_MOBILE = Pattern.compile("^\\+5939\\d{8}$");
    private static final Pattern E164_INTL = Pattern.compile("^\\+[1-9]\\d{7,14}$");

    private ContactPhoneValidator() {
    }

    /**
     * Removes formatting spaces, dashes, and parentheses after trimming.
     * Returns {@code null} when the input is {@code null} or blank.
     */
    public static String normalize(String rawPhone) {
        if (rawPhone == null) {
            return null;
        }
        String trimmed = rawPhone.trim();
        if (trimmed.isEmpty()) {
            return null;
        }
        return trimmed.replaceAll("[\\s()\\-]", "");
    }

    /**
     * Checks whether an optional phone number is either empty or valid according to
     * Ecuadorian local/international mobile or E.164 international rules.
     */
    public static boolean isValidOptional(String rawPhone) {
        if (rawPhone == null || rawPhone.isBlank()) {
            return true;
        }
        String trimmed = rawPhone.trim();
        if (!ALLOWED_RAW_CHARS.matcher(trimmed).matches()) {
            return false;
        }
        String normalized = normalize(trimmed);
        if (normalized == null || normalized.length() > 20) {
            return false;
        }
        if (normalized.startsWith("+593")) {
            return ECUADOR_INTL_MOBILE.matcher(normalized).matches();
        }
        if (normalized.startsWith("+")) {
            return E164_INTL.matcher(normalized).matches();
        }
        return ECUADOR_LOCAL_MOBILE.matcher(normalized).matches();
    }
}
