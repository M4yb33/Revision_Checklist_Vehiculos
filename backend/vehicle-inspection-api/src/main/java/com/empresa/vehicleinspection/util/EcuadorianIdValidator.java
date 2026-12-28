package com.empresa.vehicleinspection.util;

/**
 * Mathematical validator for Ecuadorian national IDs (Modulo 10 algorithm for natural persons).
 *
 * <p>Checks only structure and check-digit math; it does not call the Civil Registry or confirm
 * that an ID was officially issued.
 */
public final class EcuadorianIdValidator {

    private static final int CEDULA_LENGTH = 10;
    private static final int MAX_NATURAL_PERSON_THIRD_DIGIT = 5;
    private static final int FOREIGN_RESIDENT_PROVINCE_CODE = 30;

    private EcuadorianIdValidator() {
    }

    /**
     * Checks if a string follows the official rules for an Ecuadorian national ID.
     *
     * <p>Rules: exactly 10 digits, province code {@code 01}–{@code 24} (or {@code 30}), third
     * digit {@code 0}–{@code 5}, and a valid Modulo 10 check digit in position 10.
     *
     * @param identification ID number to validate
     * @return {@code true} if the ID is mathematically valid; {@code false} otherwise
     */
    public static boolean isValid(String identification) {
        if (identification == null || identification.length() != CEDULA_LENGTH) {
            return false;
        }

        int[] digits = new int[CEDULA_LENGTH];
        for (int i = 0; i < CEDULA_LENGTH; i++) {
            char ch = identification.charAt(i);
            if (ch < '0' || ch > '9') {
                return false;
            }
            digits[i] = ch - '0';
        }

        int provinceCode = digits[0] * 10 + digits[1];
        boolean validProvince = (provinceCode >= 1 && provinceCode <= 24)
                || provinceCode == FOREIGN_RESIDENT_PROVINCE_CODE;
        if (!validProvince) {
            return false;
        }

        if (digits[2] > MAX_NATURAL_PERSON_THIRD_DIGIT) {
            return false;
        }

        int sum = 0;
        for (int i = 0; i < CEDULA_LENGTH - 1; i++) {
            int value = (i % 2 == 0) ? digits[i] * 2 : digits[i];
            if (value >= 10) {
                value -= 9;
            }
            sum += value;
        }

        int expectedCheckDigit = (10 - (sum % 10)) % 10;
        return digits[CEDULA_LENGTH - 1] == expectedCheckDigit;
    }
}
