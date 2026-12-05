# Building Guidebook (APK)

Uses https://github.com/gioelemigno/flutter-apk-builder (Docker image
`gmigno/flutter-apk-builder`, Flutter 3.47.9, Dart 3.13.7). Guidebook needs the
tag **`3.47.9-common-v2026.11`**, which has the packages it uses cached
(`video_player`, `image_picker`, `url_launcher`, `yaml`, `archive`, `drift`, ...).
The plain `3.47.9` and `3.47.9-common` tags are not enough.

1. `git clone https://github.com/gioelemigno/flutter-apk-builder && cd flutter-apk-builder`
2. `docker pull gmigno/flutter-apk-builder:3.47.9-common-v2026.11` (large, once)
3. Put `IMAGE_TAG` and `APP_DIR` on the same line as every command:
   - Check: `IMAGE_TAG=3.47.9-common-v2026.11 APP_DIR=/path/to/guidebook ./dev.sh analyze`
     (must print "No issues found!") and the same with `./dev.sh test`
     (all tests must pass).
   - Build: `IMAGE_TAG=3.47.9-common-v2026.11 APP_DIR=/path/to/guidebook APK_NAME=guidebook.apk ./run.sh`
     -> `out/guidebook.apk` (about 65 MB, a few minutes).
   - After changing a Drift table: `./dev.sh codegen`.
   - Screenshot tests: after an intended UI change, look at the diffs in
     `test/features/failures/`, then `./dev.sh flutter test --update-goldens`.
4. Behind a proxy with its own certificate, see section 3b of the builder's
   `AGENTS.md` (`COMPOSE_FILE=compose.yaml:compose.proxy.yaml`).

The APK is signed with a debug key kept in the builder's `keystore/` folder: keep
that folder so a new build installs over the previous one (a different key cannot
update an installed app). Allow "install from unknown sources". Fonts (Inter,
Space Grotesk, JetBrains Mono) are bundled in `assets/fonts`.

See `docs/ARCHITECTURE.md` for the code structure.
