# superapp — instructions for coding agents

## Showing people

A person is their phone number. Wherever the app shows one, show their contact name when the phone has one, and the
number otherwise. Never show the email address behind a number.

Never guess a country for a number saved without one. Ask with `resolvePhoneNumber` from `numberinbox_phone`, as mail's
"To" field does, and keep the contact's name with the number chosen.

## Upstream code (`mail/`, `chat/`)

Both are forks that keep pulling from upstream: Twake Mail and Twake Chat. Every changed upstream line can conflict
with the next pull, so:

- Change upstream code only to adapt it to NumberInbox or this app.
- Put new code in our own files, in `calendar` or here. Leave only the small connection in an upstream file.
- No refactors, renames, formatting or dependency changes in upstream files.
- Before fixing a bug, check whether it is upstream's and whether they have already fixed it. If they have, take their
  fix by pulling. If not, suggest it to them, and patch it here only if this app needs it now.
- Pulling upstream is its own piece of work, never mixed with a feature.

`mail/AGENTS.md` has mail's fuller fork policy.
