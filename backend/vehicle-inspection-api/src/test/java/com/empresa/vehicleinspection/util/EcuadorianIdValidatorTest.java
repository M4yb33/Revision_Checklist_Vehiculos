package com.empresa.vehicleinspection.util;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import static org.assertj.core.api.Assertions.assertThat;

class EcuadorianIdValidatorTest {

    @ParameterizedTest
    @ValueSource(strings = {
            "0100000017", // province 01 (Azuay), valid fictitious ID
            "0100000025", // province 01 (Azuay), valid fictitious ID
            "1700000019", // province 17 (Pichincha), valid fictitious ID
            "3000000012"  // code 30 (Ecuadorians abroad), valid fictitious ID
    })
    void acceptsValidFictitiousEcuadorianCedulas(String validCedula) {
        assertThat(EcuadorianIdValidator.isValid(validCedula)).isTrue();
    }

    @Test
    void rejectsNullAndEmpty() {
        assertThat(EcuadorianIdValidator.isValid(null)).isFalse();
        assertThat(EcuadorianIdValidator.isValid("")).isFalse();
        assertThat(EcuadorianIdValidator.isValid("          ")).isFalse();
    }

    @ParameterizedTest
    @ValueSource(strings = {"010000001", "01000000170", "12345"})
    void rejectsInvalidLength(String invalidLength) {
        assertThat(EcuadorianIdValidator.isValid(invalidLength)).isFalse();
    }

    @ParameterizedTest
    @ValueSource(strings = {"010000001A", "01000000-7", " 0100000017", "0100000017 ", "0100 00017"})
    void rejectsNonNumericOrWhitespaceCharacters(String nonNumeric) {
        assertThat(EcuadorianIdValidator.isValid(nonNumeric)).isFalse();
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "0000000010", // invalid province 00
            "2500000018", // invalid province 25
            "9900000011", // invalid province 99
            "0160000014", // third digit >= 6 invalid for natural person
            "1790000010"  // third digit 9 invalid for natural person ID
    })
    void rejectsInvalidProvinceOrThirdDigitStructure(String invalidStructure) {
        assertThat(EcuadorianIdValidator.isValid(invalidStructure)).isFalse();
    }

    @ParameterizedTest
    @ValueSource(strings = {"0100000018", "0100000026", "1700000010", "3000000013"})
    void rejectsInvalidCheckDigit(String wrongCheckDigit) {
        assertThat(EcuadorianIdValidator.isValid(wrongCheckDigit)).isFalse();
    }
}
