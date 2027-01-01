# superapp

NumberInbox host app: the mail and chat forks, the calendar and Docs in one app, with one sign-in.

`mail/`, `chat/`, `calendar/` and `docs-app/` are git submodules pinned to exact commits:

```bash
git submodule update --init
```

Then build the generated code of mail and chat, with Flutter 3.47.9 on the PATH:

```bash
tool/generate.sh
```

## Store release

Tag a commit on `main` `vX.Y.Z` (the version in `pubspec.yaml`), then run Store
release in numberinbox/mobile-ci. It runs `android/fastlane` and `ios/fastlane`.

## License

AGPL-3.0, see [LICENSE](LICENSE).
