# superapp

NumberInbox host app: the mail and chat forks in one app, with one sign-in.

`mail/` and `chat/` are git submodules pinned to exact commits:

```bash
git submodule update --init
```

Then build their generated code, with Flutter 3.47.9 on the PATH:

```bash
tool/generate.sh
```

## Store release

Tag a commit on `main` `vX.Y.Z` (the version in `pubspec.yaml`), then run Store
release in numberinbox/mobile-ci. It runs `android/fastlane` and `ios/fastlane`.
