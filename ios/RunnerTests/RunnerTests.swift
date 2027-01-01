import XCTest
@testable import Runner

class ChatNotificationTests: XCTestCase {
  func testAChatPushIsChats() {
    XCTAssertTrue(NumberInboxPushPayload.isChat(["room_id": "!room:numberinbox.com", "event_id": "$event"]))
  }

  func testAChatAlertMadeByTheAppIsChats() {
    XCTAssertTrue(NumberInboxPushPayload.isChat(["payload": #"{"room_id":"!room:numberinbox.com"}"#]))
  }

  func testMailIsNotChats() {
    XCTAssertFalse(NumberInboxPushPayload.isChat(["email_id": "mail", "niAccountId": "account"]))
  }

  func testAReminderIsNotChats() {
    XCTAssertFalse(NumberInboxPushPayload.isChat(["payload": #"{"calendar_event":"event"}"#]))
  }

  func testWhatCannotBeReadIsNotChats() {
    for payload in ["{not json", "", #"["room_id"]"#] {
      XCTAssertFalse(NumberInboxPushPayload.isChat(["payload": payload]), payload)
    }
    XCTAssertFalse(NumberInboxPushPayload.isChat([:]))
  }
}
