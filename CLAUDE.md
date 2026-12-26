# 灰冠纪 Ashen Crown

- This repository is the only home of the game. Every update, fix and release goes here, on `main`.
  An earlier private repository is a frozen archive: never push new work there.
- The repository is meant to be public. Never commit keys, passwords, personal email addresses or
  other private details, in files or in commit authorship (use GitHub's no-reply address).
- The Android signing key exists only as the repository secret `ANDROID_SIGNING`. Never replace it:
  phones refuse an update signed with another key.
- Raise `packaging/VERSION` to publish a release (Android, Windows, iOS).
- Before pushing, run the checks listed in `README.md`.
- The story, characters and maps are original. Bundled art and sound must allow redistribution, and
  is listed in `CREDITS.md`.
