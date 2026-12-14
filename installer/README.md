# Fire installer (Windows)

Unsigned [Inno Setup](https://jrsoftware.org/isinfo.php) installer for `fire.exe`.

This is the **Windows** package. The macOS twin is `scripts/build-mac.sh`, which produces a signed
and notarized `dist/Fire-<version>.dmg`; it reads the same `product.json` and, unlike the list
below, takes its file associations straight out of `fire-decode`'s `ALL_EXTENSIONS`.

## Build

```pwsh
pwsh scripts/build-installer.ps1
```

That script is the entry point — don't run `ISCC` on `fire.iss` directly. It:

1. Reads **`product.json`** (repo root) — the single source of product metadata. The Cargo
   manifests carry no version, so there is nothing to keep in sync.
2. Regenerates `assets/fire.ico` from `assets/icon.png` (ImageMagick).
3. Builds `fire.exe`, `fire-cli.exe`, `fire_shellext.dll` (the Explorer thumbnail provider) and
   `fire-update.exe` (the updater) in release (`build.rs` reads the same `product.json`).
4. Writes `installer/product.generated.iss` — the `#define`s `fire.iss` `#include`s (git-ignored).
5. Compiles `fire.iss` with `ISCC` → **`dist/Fire-setup-windows-x64.exe`**, named by
   `product.json`'s `update.asset` so that every release carries it under the same name.
6. Writes its SHA-256 beside it, **`dist/Fire-setup-windows-x64.exe.sha256`**.

## Releasing

Upload both to the GitHub release: `Fire-setup-windows-x64.exe` is the installer people download,
and installed copies update themselves from it, checked against its `.sha256`. The version is in
the release's tag, not the file's name. Publish the release last (or create it as a draft and publish it once the
files are up): the updater takes whichever release GitHub calls latest, and a latest release
without the asset is a failed update on every machine until it has one. A pre-release is never
offered.

## Updates

Installed copies update themselves (`fire-update.exe`, built on
[app-update](https://github.com/psmyles/app-update)). When `fire.exe` opens a window it starts
`fire-update.exe --background`, which waits 30 seconds, checks the latest release at most once a
day, and installs a newer one while Fire keeps running: it renames every installed file to `.old`
and runs this installer with `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /NOCLOSEAPPLICATIONS
/NORESTARTAPPLICATIONS`. Nothing is closed and nothing is asked; the next launch is the new version.
A failed or interrupted update is undone. `update.log` beside `fire.exe` says what happened.

`system.toml` beside `fire.exe`, written on Fire's first launch and never rewritten, turns updates
off on one computer: `[update] enabled = false`. Uninstalling removes it, the updater's files and
any `.old` files still left (`[UninstallDelete]`).

Flags: `-SkipBuild` (reuse the existing `target/release/fire.exe` and `fire_shellext.dll`),
`-SkipIcon`.

### Prerequisites

- **Inno Setup 6** (`ISCC.exe` on `PATH` or under `Program Files\Inno Setup 6`).
- **ImageMagick** (`magick` on `PATH`) — only for the icon step; skip with `-SkipIcon`.

## What the installer does

- Per-user install (no admin) to `%LOCALAPPDATA%\Programs\Fire`, with a Start Menu shortcut and an
  optional desktop shortcut.
- An **Add fire-cli to PATH** task, ticked by default: `[Code]` (`UpdateUserPath`) appends the
  install folder to the user's `Path` (`HKCU\Environment`, kept `REG_EXPAND_SZ`), and Setup
  broadcasts the change (`ChangesEnvironment`) so new terminals see it. Unticked on a reinstall, the
  folder comes off again; uninstall always takes it off. Nothing else in the value is touched.
- **An upgrade starts from what the last install picked** (`UsePreviousTasks=yes`, Inno's
  default, as in 3D Review and Launcher): its associations, fire-cli on the Path or not, the desktop
  shortcut. A first install starts from the defaults: every association ticked, fire-cli on the
  Path, no desktop shortcut. Fire updates itself by running Setup silently (app-update), where
  nobody sees the ticks, so starting an upgrade from the defaults would quietly bring back every
  association and Path entry the artist had turned off.
- A wizard page to set Fire as the default viewer, with a checkbox **per format** plus an **"All
  supported image formats"** master toggle. All ticked by default.
- For each selected format it writes (under `HKCU`): a per-format `Fire.<format>` ProgID (e.g.
  `Fire.png`, `Fire.tga`) whose friendly type name is what Explorer shows in the **Type** column
  ("PNG image", "Truevision TGA image", …), an `OpenWithProgids` entry (adds Fire to "Open with"),
  the `.ext` default ProgID, and a Default-Programs `Capabilities` entry so Fire shows up in
  **Settings → Default apps**. Uninstall removes all of it. (The old single shared `Fire.Image`
  ProgID — which made every type read "Fire Image" — is deleted on install.)

> **Note on "default":** Windows 10/11 protect the per-extension default with a hashed `UserChoice`.
> The installer can make Fire the default for types that have no choice set yet, but it cannot
> silently override a type the user already assigned — for those, pick Fire via the "Open with"
> dialog or Settings → Default apps (where it now appears).

- An **Explorer Thumbnails** page of its own, right after the tasks: a checkbox per format,
  independent of the associations — Fire's `fire_shellext.dll` draws those formats' thumbnails
  whichever app opens them. Two columns, as in Settings ▸ Thumbnails: the formats Windows shows no
  thumbnail for (TGA, DDS, KTX / KTX2, PSD, EXR, Radiance HDR, QOI, Netpbm, Farbfeld) and the ones
  Windows already thumbnails, every one pre-ticked. The installer does none of the registry work
  itself — it runs `fire.exe --set-thumbnails "<ids>"` after copying the files, and
  `fire.exe --remove-thumbnails` on uninstall, the same code Fire's Settings ▸ Thumbnails tab uses.
  Whatever provider a format had before is saved and put back. An upgrade by hand ticks every
  format again, whatever is on now. A silent install over an earlier Fire (an update) runs
  `fire.exe --keep-thumbnails` instead, which registers again exactly the formats Fire provides
  now, so what the artist chose in Settings ▸ Thumbnails stays.
- The DLL is installed whatever is ticked, so formats can be switched on later from Settings.
  Explorer's thumbnail surrogate (`dllhost.exe`) can hold it open for a few minutes after use; an
  upgrade meets that through Setup's Restart Manager page, which offers to close it.

## Editing associations

Supported formats and their extensions live in `fire.iss` (`[Tasks]` + `[Registry]`). When
`fire-decode` gains a format, add a task and its per-extension registry rows there.

This is the one copy of that list which cannot `use` the real one — an Inno Setup script imports
nothing — so a test polices it: `fire-decode`'s `installer_associations_match_the_extension_table`
parses `fire.iss` and fails if the two sets disagree.

The thumbnails page's rows (`ListThumbFormats` in `[Code]`) mirror `fire-thumbs`'s
`formats::GROUPS`, and its `installer_thumbnail_page_matches_the_table` test holds them to it —
ids, order, which column, the extension probed on upgrade, and a caption that starts with the
table's label. A new format goes in `GROUPS` first; the test then says what the script is missing.
