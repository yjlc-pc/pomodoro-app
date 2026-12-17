# Vendored third-party packages

These are source copies of the local `m3e_player` packages originally developed
alongside this app (same author, MIT-licensed as part of the `yjlc-pc` projects).
They are vendored here so the repository builds from a fresh clone without
needing a sibling checkout:

- `m3e_player` — embeddable Material 3 Expressive player UI/controller
- `m3e_player_media_kit` — media_kit/libmpv playback engine adapter
- `m3e_player_metadata` — ID3/FLAC/Vorbis tag reader

Only `lib/`, `pubspec.yaml` and `README.md` are copied; tests and golden images
stay in the upstream player repository.
