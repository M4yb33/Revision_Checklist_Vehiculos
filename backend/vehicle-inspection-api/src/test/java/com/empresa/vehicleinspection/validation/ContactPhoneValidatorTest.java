package com.empresa.vehicleinspection.validation;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

class ContactPhoneValidatorTest {

    @Test
    void acceptsOptionalEmptyOrNullPhone() {
        assertTrue(ContactPhoneValidator.isValidOptional(null));
        assertTrue(ContactPhoneValidator.isValidOptional(""));
        assertTrue(ContactPhoneValidator.isValidOptional("   "));
        assertNull(ContactPhoneValidator.normalize("   "));
    }

    @Test
    void acceptsAndNormalizesEcuadorianLocalAndInternationalMobile() {
        assertTrue(ContactPhoneValidator.isValidOptional("0994445566"));
        assertTrue(ContactPhoneValidator.isValidOptional("099 444 5566"));
        assertEquals("0994445566", ContactPhoneValidator.normalize("099 444-5566"));

        assertTrue(ContactPhoneValidator.isValidOptional("+593994445566"));
        assertTrue(ContactPhoneValidator.isValidOptional("+593 99 444 5566"));
        assertEquals("+593994445566", ContactPhoneValidator.normalize("+593 99 444 5566"));
    }

    @Test
    void acceptsAndNormalizesE164InternationalNumbers() {
        assertTrue(ContactPhoneValidator.isValidOptional("+1 (415) 555-2671"));
        assertEquals("+14155552671", ContactPhoneValidator.normalize("+1 (415) 555-2671"));
        assertTrue(ContactPhoneValidator.isValidOptional("+34 612 345 678"));
    }

    @Test
    void rejectsIncompleteOrInvalidPhoneNumbers() {
        assertFalse(ContactPhoneValidator.isValidOptional("099123"));
        assertFalse(ContactPhoneValidator.isValidOptional("0812345678"));
        assertFalse(ContactPhoneValidator.isValidOptional("+5930994445566"));
        assertFalse(ContactPhoneValidator.isValidOptional("+59391234"));
        assertFalse(ContactPhoneValidator.isValidOptional("+0123456789"));
        assertFalse(ContactPhoneValidator.isValidOptional("099abc1234"));
    }
}
