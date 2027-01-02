@file:OptIn(ExperimentalUuidApi::class)

package app.readribbon.core

import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.uuid.ExperimentalUuidApi
import kotlin.uuid.Uuid
import org.junit.Test

// Whose things a phone holds (A83).
// A port of core/Tests/RibbonCoreTests/PhoneHolderTests.swift, case for case.
class PhoneHolderTest {
    private val ann = Uuid.parse("00000000-0000-0000-0000-00000000000a")
    private val ben = Uuid.parse("00000000-0000-0000-0000-00000000000b")

    @Test
    fun testSomebodyElseStartsClean() {
        assertTrue(PhoneHolder.makesWay(account = ben, held = ann))
    }

    @Test
    fun testTheSamePersonKeepsEverything() {
        assertFalse(PhoneHolder.makesWay(account = ann, held = ann))
    }

    @Test
    fun testAPersonWithNoAccountYetKeepsEverything() {
        assertNull(PhoneHolder.account(recorded = null, signedInAs = null, me = ann, hasSynced = false))
        assertFalse(PhoneHolder.makesWay(account = ben, held = null))
    }

    @Test
    fun testAPhoneFromBeforeItWasWrittenDownCanTell() {
        assertEquals(ann, PhoneHolder.account(recorded = null, signedInAs = ann, me = ann, hasSynced = false))
        assertEquals(ann, PhoneHolder.account(recorded = null, signedInAs = null, me = ann, hasSynced = true))
        assertNull(PhoneHolder.account(recorded = null, signedInAs = null, me = null, hasSynced = true))
    }

    @Test
    fun testWhatWasWrittenDownWins() {
        assertEquals(ann, PhoneHolder.account(recorded = ann, signedInAs = ben, me = ben, hasSynced = true))
    }
}
