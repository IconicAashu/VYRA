package com.vyra.music.data.local

import com.vyra.music.core.model.LocalProfile
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class LocalAccountCryptoTest {

    @Test
    fun `hashPin generates unique salts and verifies matching PIN only`() {
        val (salt1, hash1) = LocalAccountCrypto.hashPin("2580")
        val (salt2, hash2) = LocalAccountCrypto.hashPin("2580")

        assertNotEquals(salt1, salt2)
        assertNotEquals(hash1, hash2)
        assertTrue(LocalAccountCrypto.verifyPin("2580", salt1, hash1))
        assertFalse(LocalAccountCrypto.verifyPin("0000", salt1, hash1))
    }

    @Test
    fun `local profile initials handle single and multi word names`() {
        assertEquals("AK", LocalProfile(id = "1", name = "Aashu Kumar").initials)
        assertEquals("VY", LocalProfile(id = "2", name = "Vyra").initials)
        assertEquals("G", LocalProfile(id = "3", name = "   ").initials)
    }
}
