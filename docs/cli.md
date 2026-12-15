# fire-cli

`fire-cli` is Asset Check's checker for the Textures category. It checks images against a
technical artist's rules and says, in plain language, what is wrong, why it matters and how to fix
it. It reads images with fire-decode, Fire's own decoder, so it sees exactly what the viewer sees.
It is a console program shipped beside the viewer, built for the Asset Check `pre-commit` hook, the
Fork command, CI and Launcher tools; `review3d-cli` is its counterpart for models.

```text
fire-cli check <files>... [--rules <rules.json>] [--results <file>]
fire-cli check --staged [--rules <rules.json>] [--results <file>]
fire-cli check --files-from <list> [--rules <rules.json>] [--results <file>]
fire-cli info <files>...
fire-cli rules check <rules.json>
fire-cli rules explain <files>... --rules <rules.json>
fire-cli rules catalog
fire-cli --version | --help
```

## Where it is installed

| | |
|---|---|
| Windows | `fire-cli.exe` beside `fire.exe`, in Fire's install folder (`%LOCALAPPDATA%\Programs\Fire` for the default per-user install). |
| macOS | `Fire.app/Contents/MacOS/fire-cli`, signed with the hardened runtime like the viewer. |

On Windows, the installer's **Add fire-cli to PATH** task, ticked by default, puts Fire's install
folder on the user's PATH (so `fire` is on it too), for terminals opened after Setup. Unticking it
on a reinstall takes the folder off again, and uninstalling always does. The macOS app doesn't put
it on the PATH.

Asset Check doesn't use the PATH either way: its setup records where fire-cli is
(`.git/asset-check/tools.env`), so the hook never depends on a PATH it doesn't control.

## The contract

Every checker's contract (Lookout's `docs/CHECKERS.md`), so a tool that drives one drives the
others the same way.

- **Long options only, no prompts, no standard input.** Nothing ever waits for an answer.
- **Exit status 0**: nothing at warning level or worse was found.
- **Exit status 1**: something at warning level or worse was found, a file couldn't be checked, or
  the results couldn't be written. Info-level findings never fail a run.
- **Exit status 2**: the command line couldn't be followed (an unknown option, an option with no
  value, no images given), or the rules can't be used (they can't be read, or they have an error).
  Nothing was checked.
- **`--progress-bar auto|on|off`** is taken by every command, as every checker's is. fire-cli says
  each image on its own line, so it draws no bar whatever it's given.
- **`--results <file>`** writes Asset Check's results (below). Results an earlier run left at that
  path are removed first, on a refused command line too, so after any run the file is this run's
  or is not there.
- **A run never stops early.** Every image is tried, and the exit status gives the verdict at the
  end.
- **Plain lines.** Results go to standard output, problems to standard error, each a whole line.
  Writes to a closed pipe are ignored.
- **An empty value is the same as leaving the option out**, so a form can always pass every option.
  A value is written `--option value` or `--option=value`. `--` ends the options. Relative paths
  resolve against the working folder.

## check

```text
fire-cli check --staged --rules rules/rules.json --results .git/asset-check/results-fire-cli.json
fire-cli check T_Crate_D.png T_Crate_N.png
fire-cli check --files-from changed.txt --rules rules/rules.json
```

| Option | |
|---|---|
| `--rules <rules.json>` | Asset Check's rules (Lookout's rules format 3: `rules.json` and its category files). Each image's category comes from its extension, then its type from its name and folder, and so its settings and mode, through the `asset-rules` crate, so every checker sorts every file the same way. |
| `--staged` | The images staged for the next commit in the repository the current folder is in, checked as staged. Takes no files and no `--files-from`. |
| `--files-from <list>` | A file listing images, one per line. Windows limits a command line to about 32,000 characters, which a big commit can exceed. |
| `--results <file>` | Write Asset Check's results to this file. Its folder is created if needed. |

Without `--rules`, the catalog's defaults apply: every rule at its default (below).

**How images are read.** At full size, never downscaled, and with no colour-profile conversion, so
the alpha scan sees every pixel as stored and the colour-profile test sees the profile the file
carries. Images are decoded in parallel, at most four at once and never more than there are cores,
each with its share of the cores for the decoder's own threaded passes. A 20-texture commit of 1K–4K
PNGs and TGAs (146 MB) measured 0.3 s, and 0.13 s from the cache, on a 24-core PC.

**With `--rules`:**

- Rules with an error (what `rules check` calls one) are refused whole: nothing is checked, the
  errors are listed on standard error, and the exit status is 2.
- A file in a category another checker provides (a `.fbx` is `review3d-cli`'s), or whose extension
  no category takes, is left out: not checked and not in the results. So is a file outside Check,
  or one a Skip entry takes. A file named on the command line gets a line saying why; a staged one
  is passed over silently.
- A file gets the first type whose conditions all hold, and that type's settings: the category's
  defaults with the type's changes. A file no type takes gets the defaults.
- Each type's settings are worked out once per run, however many images have that type.

**With `--staged`:**

- With `--rules`, the rules' categories decide which staged files are this tool's. Without, every
  staged file with an extension Fire opens is checked.
- The index is read the way git itself reads it, `GIT_INDEX_FILE` included, so inside a
  `pre-commit` hook for `git commit <paths>` it is the commit's own index.
- An image with no unstaged changes is read in place. One changed again after staging is read from
  a temporary copy of what is staged; for a Git LFS file, from its object in `.git/lfs/objects/`.
- With `--rules`, each image's result is cached in `.git/asset-check/cache/`, keyed on the staged
  content, its path, the rules and this tool's version. Checking the same commit again is all but
  instant (the git commands are most of what is left), and the Fork command "Check staged files"
  fills the cache the hook then reads. Entries unused for 30 days are removed.

Each image's lines say the type it was checked as and why, or that it gets the defaults, then each
finding, worst first, with how to fix it:

```text
Checking 3 images against rules/rules.json
[1/3] Assets/Art/T_Crate_D.png
  Checked as Prop texture: name starts with "T_"; folder is in "Assets/Art/Props"
  error: This image is 4096×4096. The most allowed is 2048×2048.
    How: Scale it down so neither side is more than 2048 pixels: in Photoshop, Image > Image Size. Then save it again.
[2/3] Assets/Art/T_Crate_N.png
  Checked as Normal map (Enforce: an error stops the commit): name ends with "_N"
  It also meets Prop texture, but the first type wins.
  No problems found.
[3/3] Assets/Art/ComfyUI_00042_.png
  No type takes it, so Textures' defaults apply
  No problems found.
3 images checked: 1 error.
```

## The rules

Every rule, with its rule set, one-line description, parameters, defaults and texts, is defined in
`rules-catalog.toml` at the repository root, with the category fire-cli provides (Textures) and the
formats it reads (asset-rules' catalog format 2; see Lookout's `docs/CHECKERS.md`). The build
checks the catalog and generates the code that refers to rules from it, so a rule added there fails
the build until its check exists in `crates/fire-cli/src/checks.rs`. `fire-cli rules catalog`
prints it. Only the rules about something Unity gets wrong whatever the team's policy are on by
default; a project's rules set every rule for itself, in its Textures defaults. In short:

| Rule | Finds | Parameters (default) | Default |
|---|---|---|---|
| `texture.format` | A format not in `allowed`, judged by the file's content, not its extension. Spellings are one format: `jpg`/`jpeg`, `tif`/`tiff`. | `allowed`: the formats Unity's importer reads that Fire decodes (`png`, `jpg`, `tga`, `psd`, `tiff`, `exr`, `hdr`, `bmp`, `gif`) | on, error |
| `texture.max_size` | Either side over `max` pixels | `max` (4096) | off, error |
| `texture.min_size` | Either side under `min` pixels | `min` (16) | off, warning |
| `texture.power_of_two` | A side that isn't a power of two | - | off, warning |
| `texture.multiple_of_4` | A side that isn't a multiple of 4 | - | off, warning |
| `texture.square` | Width and height that differ | - | off, warning |
| `texture.unused_alpha` | An alpha channel in which every pixel is fully opaque | - | off, warning |
| `texture.alpha_required` | No alpha channel, or one that is fully opaque | - | off, error |
| `texture.bit_depth` | A bit depth not in `allowed`; and a palette image, unless `palette` is true | `allowed` (`[8]`), `palette` (false) | off, warning |
| `texture.color_profile` | An embedded ICC profile that isn't sRGB (Unity ignores profiles) | - | on, warning |
| `texture.generation_metadata` | An AI generator's data: PNG text chunks (`parameters`, `prompt`, `workflow`, InvokeAI's, Fooocus's, NovelAI's), or XMP marking the image as made by generative AI | - | off, warning |
| `texture.file_size` | A file over `max_mb` megabytes | `max_mb` (50) | off, warning |
| `texture.psd_composite` | A PSD saved without Maximize Compatibility, so it has no merged image for Unity to import | - | on, error |
| `texture.psb` | A PSB (Large Document Format) file | - | off, error |

- **Sizes** are a surface's: for a DDS or KTX cubemap, array or volume, one face's.
- **Bit depth** is the file's own: a 4-bit palette PNG is 4, a half-float EXR 16 (float). `allowed`
  lists bits per channel.
- **A colour profile** is sRGB when converting from it to sRGB moves no colour by more than one 8-bit
  code, whatever its name or byte layout. A greyscale profile is sRGB when its tone curve is.
- **A PSB, and a PSD with no merged image,** can't be decoded, so they are checked on what their
  header says: the size, bit depth, format and file-size rules run, and the rules that need pixels
  (alpha, colour profile) don't.

## info

```text
fire-cli info T_Crate_D.png
```

What Fire's decoder sees in each image, as the rules measure it:

```text
T_Crate_D.png
  Format        PNG
  Size          2048×2048
  Bit depth     8 bits per channel
  Channels      RGBA (the alpha is fully opaque)
  ICC profile   "Display P3" (not sRGB)
  File size     4.2 MB
  AI metadata   a "parameters" text chunk
```

Exit status 1 if a file couldn't be read.

## rules check, rules explain and rules catalog

For the technical artist who writes the rules. `check` and `explain` are the `asset-rules` crate's
own, so `review3d-cli rules ...` says the same thing about the same rules and the same file.

- **`rules check <rules.json>`** lists the problems in the rules, as Lookout's `docs/FORMAT.md`
  lists them, each with the file and where in it: errors (which make every checker refuse the
  rules) and warnings. It reads the categories fire-cli checks against fire-cli's catalog: a rule
  fire-cli doesn't have, a parameter of the wrong kind or out of range, a format it can't read.
  Exit status 2 on an error, 1 on a warning or a tool older than `requires` asks for, 0 with
  neither.
- **`rules explain <files>... --rules <rules.json>`** says, for each file, how it's checked: its
  category, whether Check or a Skip entry leaves it out, every type tried in order and the
  condition that decided it, the later types it also meets, and its mode. Files are matched
  against the repository the current folder is in.
- **`rules catalog`** prints fire-cli's rules catalog as JSON, with its version, for Lookout: the
  category it provides, and every rule, its rule set, description, parameters, defaults and texts.

## Results

`--results` writes `asset-check.results` version 2, the format every checker writes, defined and
written by the `asset-rules` crate. The Launcher's Asset Check window, the Unity tool and CI all read
it.

```json
{
  "schema": "asset-check.results",
  "version": 2,
  "tool": { "name": "fire-cli", "version": "0.10.0" },
  "rules": { "commit": "1a2b3c4", "digest": "sha256:…" },
  "context": { "branch": "main" },
  "findings": [],
  "files": [
    {
      "path": "Assets/Art/Props/T_Crate_D.png",
      "category": "textures",
      "type": "Prop texture",
      "matched": [
        { "attribute": "name", "operator": "starts_with", "values": ["T_"], "tested": "T_Crate_D" },
        { "attribute": "folder", "operator": "in", "values": ["Assets/Art/Props"], "tested": "Assets/Art/Props" }
      ],
      "also_matches": [],
      "mode": "advise",
      "status": "checked", "problem": null,
      "findings": [
        {
          "rule": "texture.max_size", "severity": "error", "title": "Too large",
          "what": "This image is 4096×4096. The most allowed is 2048×2048.",
          "why": "Every doubling of width and height takes four times the memory and download size in the game.",
          "how": "Scale it down so neither side is more than 2048 pixels: in Photoshop, Image > Image Size. Then save it again.",
          "note": "Quest budget for props.",
          "measured": { "width": 4096, "height": 4096 }, "limit": { "max": 2048 },
          "objects": [], "fix": null
        }
      ]
    }
  ]
}
```

- **`path`** is repository-relative with `/` separators; outside a repository, the path as given.
- **`type`** is the type's name, or `null` for a file no type takes, which gets the defaults;
  **`matched`** is why it got its type, and **`also_matches`** the later types it also meets.
- **`mode`** is the file's: its type's, else its category's, else the project's. The Asset Check
  window offers Commit anyway unless an Error finding is in a file whose mode is `enforce`.
- **`status`** is `checked`, or `unreadable` with `problem` saying why (a file that isn't an image
  Fire can read, staged content that can't be read).
- **The top-level `findings`** are about the run rather than one file: `tool.too_old` when the rules
  ask for a newer `fire-cli`.
- **Without `--rules`**, each file's `category` is `textures`, `type` is `null`, `mode` is
  `advise`, and `rules.digest` is the digest of the catalog's defaults.
- **`fix`** is always `null`: automatic fixes come later.
