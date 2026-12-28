package com.linagora.android.tmail

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PushRoutingTest {
    @Test
    fun `the mail platform's notifications stay with mail`() {
        val mail = setOf("schemaVersion", "eventType", "deliveryId", "stalwartAccountId", "emailId", "google.message_id")

        assertFalse(PushRouting.isChat(mail))
    }

    @Test
    fun `a chat message goes to chat`() {
        assertTrue(PushRouting.isChat(setOf("event_id", "room_id", "prio", "unread", "google.message_id")))
    }

    @Test
    fun `chat's clearing notification names no event and still goes to chat`() {
        assertTrue(PushRouting.isChat(setOf("unread", "prio", "google.message_id")))
    }
}
