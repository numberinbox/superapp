# Superapp test plan

Covers mail, chat, one sign-in, the API and the chat server, from local tests to launch.
Not covered: voice/video calls and chat notifications while the app is closed (neither is set up yet).

## Rules
- Test first: each bug found gets a failing automated test, then the fix, where we own the code. Upstream bugs are only recorded.
- Rounds 1 to 4 use the local stack and `+1 212 555 01xx` test numbers only.
- Never print codes, passwords or recovery keys. Check logs for them.
- A round starts when the one before it passes.

## Round 1: automated
| Repo | Run |
|---|---|
| API | `./mvnw -B -ntp verify` |
| Mail, chat, superapp | `flutter test`, `flutter analyze` |
| Chat server | config and image tests (chat production plan, step 1) |

The superapp's CI (`.github/workflows/ci.yml`) runs its tests, the chat fork's tests for our changes and a debug
Android build. Gap to close: mail's tests run only on its own pull requests.

## Round 2: one person, Android emulator
| # | Do | Expect |
|---|---|---|
| 1 | Sign in with a new number | One code opens both mail and chat |
| 2 | Wrong code; expired code | Clear message, no sign-in |
| 3 | Close and reopen the app | Still signed in to both |
| 4 | Sign out from mail; then from chat | Both signed out each time, sign-in screen shown |
| 5 | Sign in with another number on the same phone | Nothing left from the first number |
| 6 | Sign in again; then on a wiped app | Old encrypted messages open, no "Verify this device" |
| 7 | Reset encryption in chat, then sign in again | New messages open; the new key was saved |
| 8 | Mail: receive, read, reply, attach, search, delete | Works as in the current mail app |
| 9 | Settings in mail and in chat, scrolled to the end | Every item reachable (chat did not scroll in an earlier emulator run) |
| 10 | Switch Mail/Chat with a draft open in each | Drafts and position kept; back button stays in the right app |
| 11 | Contacts: allow, deny, number without a country code | List shown; app still usable; country asked |
| 12 | Small screen, large text, dark mode | Nothing cut off |
| 13 | Delete the account | Mail account and recovery key gone; note what stays in chat |

## Round 3: two people, Android emulator and iPhone simulator
This is also the first iOS run. Repeat 1, 4, 6 and 8 on the iPhone first.

| # | Do | Expect |
|---|---|---|
| 14 | Start a chat from a contact, reply | Both see the messages and the right number or name |
| 15 | Encrypted chat both ways | Both can read it; the server holds no readable text |
| 16 | Photo, file and voice message; one over 50 MB | Open on the other phone; the large one is refused clearly |
| 17 | Edit, delete, react, read ticks | Same on both |
| 18 | Group of three | Everyone gets messages; a new member can join |
| 19 | Message someone who has not signed up | One invite SMS queued; the chat is there after they sign up |
| 20 | Mail to the same contact | Arrives in the other person's mail |

## Round 4: when things fail
| # | Break | Expect |
|---|---|---|
| 21 | No network, then back | App opens, messages send later, nothing is lost or doubled |
| 22 | Chat server down | Mail still works; chat recovers on its own |
| 23 | API down at first sign-in, while the key is saved | Known limit: record what the user sees |
| 24 | Mail server down | Chat still works |
| 25 | Wipe the chat server's local media | Photos and thumbnails open from S3 |
| 26 | Restore a chat database backup into an empty database | Old chats open |
| 27 | One number calls the API with another's login; open the chat admin address | Refused; not reachable |
| 28 | Search API, chat server and app logs | No codes, passwords or keys |

## Round 5: production, before users
After the chat production plan is deployed, on real phones (one Android, one iPhone), with numbers the owner controls.
- Real SMS code, and a real invite SMS with a working link.
- Repeat 1, 4, 6, 14, 15, 16 and 20.
- Mail to and from an outside provider.
- Mail notification while the app is closed, showing as NumberInbox.
- A photo is in the R2 bucket. The daily backup includes the chat database.
- Alerts arrive when the chat server is stopped on purpose.
- The superapp replaces the mail app (`com.numberinbox.app`): update over the released mail app with a signed-in user and check that mail survives, on real phones and from each store.

## Ready to launch when
- Rounds 1 to 5 pass, and every open problem is fixed or accepted by the owner.
- No lost messages, no wrong-person data and no secrets in logs. These are never accepted.
- The privacy policy covers chats and the recovery key, and it is decided what happens to chats when an account is deleted.
