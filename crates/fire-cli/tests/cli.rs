//! `fire-cli` end to end: the built binary, run on generated images.
//!
//! Every fixture is written in code rather than committed: an image with an unused alpha channel,
//! a 16-bit one, one with a Display P3 profile, one with a generator's text chunk, a WebP, and a
//! PSD saved without a merged image. The rules are written in code too, from fire-cli's own
//! catalog. `--staged` runs in a temporary git repository with the rules inside it.

use std::path::{Path, PathBuf};
use std::process::{Command, Output};
use std::sync::atomic::{AtomicU64, Ordering};

use asset_rules::catalog::Catalog;
use asset_rules::results::{Results, Severity, Status};
use asset_rules::rules::Mode;
use serde_json::{json, Map, Value};

// --- running it ---------------------------------------------------------------------------------

/// Runs `fire-cli` in `dir`, with git's system and global settings kept out.
fn fire_cli(dir: &Path, args: &[&str]) -> Output {
    Command::new(env!("CARGO_BIN_EXE_fire-cli"))
        .current_dir(dir)
        .args(args)
        .env("GIT_CONFIG_NOSYSTEM", "1")
        .env("GIT_CONFIG_GLOBAL", dir.join("no-global-config"))
        .output()
        .expect("run fire-cli")
}

fn stdout(output: &Output) -> String {
    String::from_utf8_lossy(&output.stdout).into_owned()
}

fn code(output: &Output) -> i32 {
    output.status.code().expect("an exit code")
}

/// A folder under the system's temporary folder, removed when dropped.
struct TempDir(PathBuf);

impl TempDir {
    fn new() -> TempDir {
        static NEXT: AtomicU64 = AtomicU64::new(0);
        let dir = std::env::temp_dir().join(format!(
            "fire-cli-test-{}-{}",
            std::process::id(),
            NEXT.fetch_add(1, Ordering::Relaxed)
        ));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        TempDir(dir)
    }

    fn path(&self) -> &Path {
        &self.0
    }

    fn write(&self, relative: &str, bytes: &[u8]) -> PathBuf {
        let path = self.0.join(relative);
        std::fs::create_dir_all(path.parent().unwrap()).unwrap();
        std::fs::write(&path, bytes).unwrap();
        path
    }
}

impl Drop for TempDir {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.0);
    }
}

/// The rule ids found in the results entry for `path`.
fn rules_of(results: &Results, path: &str) -> Vec<String> {
    entry(results, path)
        .findings
        .iter()
        .map(|f| f.rule.clone())
        .collect()
}

fn entry<'a>(results: &'a Results, path: &str) -> &'a asset_rules::results::FileResult {
    results
        .files
        .iter()
        .find(|f| f.path == path)
        .unwrap_or_else(|| panic!("no entry for {path}: {results:#?}"))
}

// --- fixtures -----------------------------------------------------------------------------------

fn png(width: u32, height: u32, color: image::ExtendedColorType, pixels: &[u8]) -> Vec<u8> {
    use image::ImageEncoder;
    let mut out = Vec::new();
    image::codecs::png::PngEncoder::new(&mut out)
        .write_image(pixels, width, height, color)
        .unwrap();
    out
}

fn rgb8(width: u32, height: u32) -> Vec<u8> {
    let pixels: Vec<u8> = (0..width * height * 3).map(|i| (i % 251) as u8).collect();
    png(width, height, image::ExtendedColorType::Rgb8, &pixels)
}

/// An RGBA image whose alpha is 255 everywhere.
fn opaque_rgba8(width: u32, height: u32) -> Vec<u8> {
    let pixels: Vec<u8> = (0..width * height)
        .flat_map(|i| [(i % 200) as u8, 40, 90, 255])
        .collect();
    png(width, height, image::ExtendedColorType::Rgba8, &pixels)
}

fn rgb16(width: u32, height: u32) -> Vec<u8> {
    let pixels: Vec<u8> = (0..width * height * 3)
        .flat_map(|i| ((i * 257) as u16).to_be_bytes())
        .collect();
    png(width, height, image::ExtendedColorType::Rgb16, &pixels)
}

/// A Display P3 profile: P3's primaries, D65 white and sRGB's tone curve, named as Apple's is.
fn display_p3() -> Vec<u8> {
    use lcms2::{CIExyY, CIExyYTRIPLE, Locale, Profile, Tag, TagSignature, ToneCurve, MLU};
    let xy = |x, y| CIExyY { x, y, Y: 1.0 };
    let trc =
        ToneCurve::new_parametric(4, &[2.4, 1.0 / 1.055, 0.055 / 1.055, 1.0 / 12.92, 0.04045])
            .unwrap();
    let primaries = CIExyYTRIPLE {
        Red: xy(0.680, 0.320),
        Green: xy(0.265, 0.690),
        Blue: xy(0.150, 0.060),
    };
    let mut profile =
        Profile::new_rgb(&xy(0.3127, 0.3290), &primaries, &[&trc, &trc, &trc]).unwrap();
    let mut name = MLU::new(1);
    name.set_text("Display P3", Locale::none());
    profile.write_tag(TagSignature::ProfileDescriptionTag, Tag::MLU(&name));
    profile.icc().unwrap()
}

fn with_icc(icc: Vec<u8>) -> Vec<u8> {
    use image::ImageEncoder;
    let pixels: Vec<u8> = (0..16 * 16 * 3).map(|i| (i % 256) as u8).collect();
    let mut out = Vec::new();
    let mut encoder = image::codecs::png::PngEncoder::new(&mut out);
    encoder.set_icc_profile(icc).unwrap();
    encoder
        .write_image(&pixels, 16, 16, image::ExtendedColorType::Rgb8)
        .unwrap();
    out
}

/// `png` with a `tEXt` chunk added after its header, as a generator writes one.
fn with_text(png: &[u8], key: &str, text: &str) -> Vec<u8> {
    let mut data = key.as_bytes().to_vec();
    data.push(0);
    data.extend_from_slice(text.as_bytes());
    let mut chunk = (data.len() as u32).to_be_bytes().to_vec();
    let start = chunk.len();
    chunk.extend_from_slice(b"tEXt");
    chunk.extend_from_slice(&data);
    let crc = crc32(&chunk[start..]);
    chunk.extend_from_slice(&crc.to_be_bytes());
    let after_header = 8 + 8 + 13 + 4; // signature, IHDR's length and type, its data, its CRC
    [&png[..after_header], &chunk, &png[after_header..]].concat()
}

fn crc32(data: &[u8]) -> u32 {
    let mut crc = 0xffff_ffffu32;
    for &b in data {
        crc ^= u32::from(b);
        for _ in 0..8 {
            crc = (crc >> 1) ^ (0xedb8_8320 & (crc & 1).wrapping_neg());
        }
    }
    !crc
}

fn webp(width: u32, height: u32) -> Vec<u8> {
    let pixels: Vec<u8> = (0..width * height * 4).map(|i| (i % 256) as u8).collect();
    let mut out = Vec::new();
    image_webp::WebPEncoder::new(&mut out)
        .encode(&pixels, width, height, image_webp::ColorType::Rgba8)
        .unwrap();
    out
}

/// A 1×1 RGB PSD as Photoshop writes one without Maximize Compatibility: a white merged image,
/// and `hasRealMergedData` cleared in the Version Info resource.
#[cfg(feature = "psd")]
fn psd_without_merged_image() -> Vec<u8> {
    let mut info = 1u32.to_be_bytes().to_vec();
    info.push(0); // hasRealMergedData
    for name in ["Adobe Photoshop", "Adobe Photoshop 2026"] {
        let units: Vec<u16> = name.encode_utf16().collect();
        info.extend((units.len() as u32).to_be_bytes());
        info.extend(units.iter().flat_map(|u| u.to_be_bytes()));
    }
    info.extend(1u32.to_be_bytes());
    let mut resource = b"8BIM".to_vec();
    resource.extend(1057u16.to_be_bytes());
    resource.extend([0, 0]);
    resource.extend((info.len() as u32).to_be_bytes());
    resource.extend(&info);
    if info.len() % 2 == 1 {
        resource.push(0);
    }

    let mut b = b"8BPS".to_vec();
    b.extend(1u16.to_be_bytes());
    b.extend([0; 6]);
    b.extend(3u16.to_be_bytes()); // channels
    b.extend(1u32.to_be_bytes()); // height
    b.extend(1u32.to_be_bytes()); // width
    b.extend(8u16.to_be_bytes()); // depth
    b.extend(3u16.to_be_bytes()); // RGB
    b.extend(0u32.to_be_bytes()); // colour mode data
    b.extend((resource.len() as u32).to_be_bytes());
    b.extend(&resource);
    b.extend(0u32.to_be_bytes()); // layer and mask info
    b.extend(0u16.to_be_bytes()); // raw
    b.extend([255, 255, 255]);
    b
}

// --- rules ----------------------------------------------------------------------------------------

/// fire-cli's own catalog, as it was built with.
fn catalog() -> Catalog {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../rules-catalog.toml");
    Catalog::from_toml(&std::fs::read_to_string(path).unwrap()).unwrap()
}

/// A textures category file: every rule at the catalog's default, with `changes` (rule ID to a
/// setting) over them, and `types`.
fn textures(changes: Value, types: Value) -> Value {
    let mut defaults = Map::new();
    for (id, setting) in catalog().starting_defaults("textures", None) {
        let params: Map<String, Value> = setting.params.into_iter().collect();
        let mut entry = json!({ "severity": setting.severity.unwrap().as_str() });
        if !params.is_empty() {
            entry["params"] = Value::Object(params);
        }
        defaults.insert(id, entry);
    }
    for (id, change) in changes.as_object().unwrap() {
        let entry = defaults
            .get_mut(id)
            .unwrap_or_else(|| panic!("no rule {id}"));
        for (key, value) in change.as_object().unwrap() {
            if key == "params" {
                for (param, value) in value.as_object().unwrap() {
                    entry["params"][param] = value.clone();
                }
            } else {
                entry[key] = value.clone();
            }
        }
    }
    json!({
        "version": 3, "category": "textures", "checker": "fire-cli",
        "formats": ["png", "tga", "psd", "webp"],
        "defaults": defaults,
        "types": types
    })
}

/// Writes rules into `dir/rules`: `rules.json` checking `check`, with `skip`, and the textures
/// category file `textures`, and a models one for review3d-cli.
fn write_rules(dir: &TempDir, check: &[&str], skip: Value, textures: &Value) {
    let rules = json!({
        "version": 3, "mode": "advise", "check": check, "skip": skip,
        "requires": { "fire-cli": env!("FIRE_VERSION") },
        "categories": ["textures", "models"]
    });
    dir.write("rules/rules.json", rules.to_string().as_bytes());
    dir.write(
        "rules/categories/textures.json",
        textures.to_string().as_bytes(),
    );
    let models = json!({
        "version": 3, "category": "models", "checker": "review3d-cli", "formats": ["fbx"],
        "defaults": {}, "types": []
    });
    dir.write(
        "rules/categories/models.json",
        models.to_string().as_bytes(),
    );
}

/// One type that takes every PNG: "Prop texture".
fn every_png(name: &str, changes: Value) -> Value {
    json!([{
        "name": name,
        "conditions": [{ "attribute": "extension", "operator": "in", "values": ["png"] }],
        "changes": changes
    }])
}

// --- the tests ----------------------------------------------------------------------------------

/// With no rules given, only what Unity gets wrong whatever the team's policy is reported: a
/// format it can't import, a colour profile it ignores, a PSD with no merged image.
#[test]
fn the_defaults_report_what_unity_gets_wrong() {
    let dir = TempDir::new();
    dir.write("clean.png", &rgb8(64, 64));
    dir.write("p3.png", &with_icc(display_p3()));
    dir.write("generated.webp", &webp(8, 8));
    #[cfg(feature = "psd")]
    dir.write("flat.psd", &psd_without_merged_image());
    let files: Vec<&str> = ["clean.png", "p3.png", "generated.webp"]
        .into_iter()
        .chain(cfg!(feature = "psd").then_some("flat.psd"))
        .collect();
    let mut args = vec!["check"];
    args.extend(&files);
    args.extend(["--results", "out/results.json"]);
    let output = fire_cli(dir.path(), &args);
    assert_eq!(code(&output), 1, "{}", stdout(&output));

    // Read back as Asset Check's results, which checks the schema and version.
    let results = Results::read(&dir.path().join("out/results.json")).unwrap();
    assert_eq!(results.tool.name, "fire-cli");
    assert_eq!(results.files.len(), files.len());
    let clean = entry(&results, "clean.png");
    assert_eq!(clean.category.as_deref(), Some("textures"));
    assert_eq!(clean.kind, None);
    assert_eq!(clean.mode, Some(Mode::Advise));
    assert_eq!(clean.status, Status::Checked);
    assert!(clean.findings.is_empty());

    let p3 = &entry(&results, "p3.png").findings;
    assert_eq!(p3.len(), 1);
    assert_eq!(p3[0].rule, "texture.color_profile");
    assert_eq!(p3[0].severity, Severity::Warning);
    assert!(p3[0].what.contains("\"Display P3\""), "{}", p3[0].what);

    let webp = &entry(&results, "generated.webp").findings;
    assert_eq!(webp.len(), 1);
    assert_eq!(webp[0].rule, "texture.format");
    assert_eq!(webp[0].severity, Severity::Error);
    assert!(webp[0].why.contains("can't read"), "{}", webp[0].why);

    #[cfg(feature = "psd")]
    assert_eq!(rules_of(&results, "flat.psd"), ["texture.psd_composite"]);
}

/// A type's changes turn rules on, set their limits, and carry the technical artist's note.
#[test]
fn a_types_changes_turn_rules_on() {
    let dir = TempDir::new();
    dir.write("opaque.png", &opaque_rgba8(64, 64));
    dir.write("deep.png", &rgb16(16, 16));
    dir.write(
        "ai.png",
        &with_text(&rgb8(16, 16), "parameters", "a crate, steps: 20"),
    );
    let changes = json!({
        "texture.max_size": { "severity": "error", "params": { "max": 32 },
                              "note": "Quest budget for props." },
        "texture.unused_alpha": { "severity": "warning" },
        "texture.bit_depth": { "severity": "warning" },
        "texture.generation_metadata": { "severity": "error" }
    });
    write_rules(
        &dir,
        &["**"],
        json!([]),
        &textures(json!({}), every_png("Prop texture", changes)),
    );
    let output = fire_cli(
        dir.path(),
        &[
            "check",
            "opaque.png",
            "deep.png",
            "ai.png",
            "--rules",
            "rules/rules.json",
            "--results",
            "r.json",
        ],
    );
    assert_eq!(code(&output), 1, "{}", stdout(&output));
    let results = Results::read(&dir.path().join("r.json")).unwrap();
    assert_eq!(
        rules_of(&results, "opaque.png"),
        ["texture.max_size", "texture.unused_alpha"]
    );
    assert_eq!(rules_of(&results, "deep.png"), ["texture.bit_depth"]);
    assert_eq!(
        rules_of(&results, "ai.png"),
        ["texture.generation_metadata"]
    );

    let opaque = entry(&results, "opaque.png");
    assert_eq!(opaque.kind.as_deref(), Some("Prop texture"));
    assert_eq!(opaque.matched[0].describe(), "extension is one of \"png\"");
    let max_size = &opaque.findings[0];
    assert_eq!(max_size.note.as_deref(), Some("Quest budget for props."));
    assert_eq!(
        max_size.what,
        "This image is 64×64. The most allowed is 32×32."
    );
    assert!(entry(&results, "ai.png").findings[0]
        .what
        .contains("\"parameters\""));

    // What the console says: the type and why, the finding, then how to fix it.
    let out = stdout(&output);
    assert!(
        out.contains("Checked as Prop texture: extension is one of \"png\""),
        "{out}"
    );
    assert!(out.contains("error: This image is 64×64."), "{out}");
    assert!(out.contains("How: Scale it down"), "{out}");
}

/// 0 when nothing at warning level or worse was found, 1 when something was, 2 for a command line
/// that can't be followed or rules that can't be used, which also removes results an earlier run
/// left.
#[test]
fn exit_codes_and_stale_results() {
    let dir = TempDir::new();
    dir.write("odd.png", &rgb8(30, 30));
    write_rules(
        &dir,
        &["**"],
        json!([]),
        &textures(
            json!({ "texture.power_of_two": { "severity": "info" } }),
            json!([]),
        ),
    );
    let rules = ["--rules", "rules/rules.json"];
    let output = fire_cli(
        dir.path(),
        &[&["check", "odd.png", "--results", "r.json"][..], &rules].concat(),
    );
    assert_eq!(
        code(&output),
        0,
        "an info-level finding doesn't fail the run: {}",
        stdout(&output)
    );
    let results = Results::read(&dir.path().join("r.json")).unwrap();
    assert_eq!(rules_of(&results, "odd.png"), ["texture.power_of_two"]);
    // No type: the category's defaults, said as such.
    assert!(
        stdout(&output).contains("No type takes it, so Textures' defaults apply"),
        "{}",
        stdout(&output)
    );

    let refused = fire_cli(
        dir.path(),
        &["check", "odd.png", "--bogus", "--results", "r.json"],
    );
    assert_eq!(code(&refused), 2);
    assert!(!dir.path().join("r.json").exists(), "stale results removed");

    let missing = fire_cli(dir.path(), &["check", "missing.png", "--results", "r.json"]);
    assert_eq!(code(&missing), 1, "a file that can't be read fails the run");
    let results = Results::read(&dir.path().join("r.json")).unwrap();
    assert_eq!(entry(&results, "missing.png").status, Status::Unreadable);

    assert_eq!(code(&fire_cli(dir.path(), &[])), 2);
    assert_eq!(code(&fire_cli(dir.path(), &["--version"])), 0);
    assert_eq!(code(&fire_cli(dir.path(), &["--help"])), 0);
    assert_eq!(
        code(&fire_cli(
            dir.path(),
            &["check", "odd.png", "--progress-bar", "off"]
        )),
        0
    );
}

/// Rules with an error are refused whole: nothing is checked, and the run says why.
#[test]
fn rules_with_an_error_are_refused() {
    let dir = TempDir::new();
    dir.write("odd.png", &rgb8(30, 30));
    let mut file = textures(json!({}), json!([]));
    file["defaults"]["texture.max_sise"] = json!({ "severity": "error" });
    write_rules(&dir, &["**"], json!([]), &file);
    let output = fire_cli(
        dir.path(),
        &[
            "check",
            "odd.png",
            "--rules",
            "rules/rules.json",
            "--results",
            "r.json",
        ],
    );
    assert_eq!(code(&output), 2, "{}", stdout(&output));
    let said = String::from_utf8_lossy(&output.stderr).into_owned();
    assert!(
        said.contains("they have errors, so nothing was checked"),
        "{said}"
    );
    assert!(said.contains("texture.max_sise"), "{said}");
    assert!(!dir.path().join("r.json").exists());
}

#[test]
fn files_from_lists_the_images() {
    let dir = TempDir::new();
    dir.write("a.png", &rgb8(8, 8));
    dir.write("sub/b.png", &rgb8(8, 8));
    dir.write("list.txt", b"a.png\n\nsub/b.png\n");
    let output = fire_cli(
        dir.path(),
        &["check", "--files-from", "list.txt", "--results", "r.json"],
    );
    assert_eq!(code(&output), 0, "{}", stdout(&output));
    let results = Results::read(&dir.path().join("r.json")).unwrap();
    let paths: Vec<&str> = results.files.iter().map(|f| f.path.as_str()).collect();
    assert_eq!(paths, ["a.png", "sub/b.png"]);
}

#[test]
fn info_says_what_the_decoder_sees() {
    let dir = TempDir::new();
    dir.write("p3.png", &with_icc(display_p3()));
    let output = fire_cli(dir.path(), &["info", "p3.png"]);
    assert_eq!(code(&output), 0);
    let out = stdout(&output);
    assert!(out.contains("PNG"), "{out}");
    assert!(out.contains("16×16"), "{out}");
    assert!(out.contains("\"Display P3\" (not sRGB)"), "{out}");
    assert_eq!(code(&fire_cli(dir.path(), &["info", "missing.png"])), 1);
}

// --- --staged, with rules ------------------------------------------------------------------------

/// Runs git in `dir`, failing the test if it fails.
fn git(dir: &Path, args: &[&str]) -> String {
    let output = Command::new("git")
        .arg("-C")
        .arg(dir)
        .args([
            "-c",
            "user.name=Test",
            "-c",
            "user.email=test@example.com",
            "-c",
            "commit.gpgsign=false",
            "-c",
            "core.autocrlf=false",
        ])
        .args(args)
        .env("GIT_CONFIG_NOSYSTEM", "1")
        .env("GIT_CONFIG_GLOBAL", dir.join("no-global-config"))
        .output()
        .expect("run git");
    assert!(
        output.status.success(),
        "git {args:?}: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    String::from_utf8(output.stdout).unwrap()
}

/// A project on `main` with its rules in `rules/`: textures go to fire-cli, models to
/// review3d-cli; `T_*_N` is a Normal map (enforced, with an opaque alpha an error), `T_*` any
/// other Texture (at most 100 pixels a side); only `Assets/` is checked, and `Assets/Plugins`
/// is skipped.
fn project() -> TempDir {
    let dir = TempDir::new();
    git(dir.path(), &["init", "-q", "-b", "main"]);
    let types = json!([
        { "name": "Normal map", "mode": "enforce",
          "conditions": [{ "attribute": "name", "operator": "matches", "values": ["T_*_N"] }],
          "changes": { "texture.unused_alpha": { "severity": "error" } } },
        { "name": "Texture",
          "conditions": [{ "attribute": "name", "operator": "starts_with", "values": ["T_"] }],
          "changes": { "texture.max_size": { "severity": "error", "params": { "max": 100 } } } }
    ]);
    let skip = json!([{
        "label": "Third-party",
        "conditions": [{ "attribute": "folder", "operator": "in", "values": ["Assets/Plugins"] }]
    }]);
    write_rules(&dir, &["Assets/**"], skip, &textures(json!({}), types));
    dir.write("README.md", b"a project");
    git(dir.path(), &["add", "."]);
    git(dir.path(), &["commit", "-q", "--no-verify", "-m", "rules"]);
    dir
}

/// The staged images are matched by asset-rules, checked as staged, and cached: the second run
/// reads every file from the cache and gives the same results.
#[test]
fn staged_images_are_checked_as_staged_and_cached() {
    let dir = project();
    dir.write("Assets/T_Crate_N.png", &opaque_rgba8(32, 32));
    dir.write("Assets/T_Crate_D.png", &rgb8(64, 64));
    dir.write("Assets/ComfyUI_00042_.png", &rgb8(8, 8));
    dir.write("Assets/SM_Rock.fbx", b"a model");
    dir.write("Assets/notes.txt", b"not an asset");
    git(dir.path(), &["add", "Assets"]);
    // Changed after staging, past Texture's limit: the staged 64×64 is what must be checked.
    dir.write("Assets/T_Crate_D.png", &rgb8(400, 400));

    let args = [
        "check",
        "--staged",
        "--rules",
        "rules/rules.json",
        "--results",
        ".git/asset-check/results-fire-cli.json",
    ];
    let first = fire_cli(dir.path(), &args);
    assert_eq!(code(&first), 1, "{}", stdout(&first));
    let results_path = dir.path().join(".git/asset-check/results-fire-cli.json");
    let results = Results::read(&results_path).unwrap();

    let paths: Vec<&str> = results.files.iter().map(|f| f.path.as_str()).collect();
    assert_eq!(
        paths,
        [
            "Assets/ComfyUI_00042_.png",
            "Assets/T_Crate_D.png",
            "Assets/T_Crate_N.png"
        ],
        "only this tool's files: not the model, not the text file"
    );
    let normal = entry(&results, "Assets/T_Crate_N.png");
    assert_eq!(normal.kind.as_deref(), Some("Normal map"));
    assert_eq!(normal.mode, Some(Mode::Enforce));
    assert_eq!(normal.also_matches, ["Texture"]);
    assert_eq!(
        rules_of(&results, "Assets/T_Crate_N.png"),
        ["texture.unused_alpha"]
    );
    let diffuse = entry(&results, "Assets/T_Crate_D.png");
    assert_eq!(diffuse.kind.as_deref(), Some("Texture"));
    assert_eq!(diffuse.mode, Some(Mode::Advise));
    assert!(
        diffuse.findings.is_empty(),
        "the staged content was checked, not the working file"
    );
    // No type takes it: the category's defaults, which find nothing in it.
    let generated = entry(&results, "Assets/ComfyUI_00042_.png");
    assert_eq!(generated.kind, None);
    assert!(generated.findings.is_empty());
    assert_eq!(results.context.branch.as_deref(), Some("main"));
    let out = stdout(&first);
    assert!(
        out.contains(
            "Checked as Normal map (Enforce: an error stops the commit): name matches \"T_*_N\""
        ),
        "{out}"
    );
    assert!(
        out.contains("It also meets Texture, but the first type wins."),
        "{out}"
    );

    let second = fire_cli(dir.path(), &args);
    assert_eq!(code(&second), 1);
    let cached = stdout(&second).matches("from the cache").count();
    assert_eq!(cached, 3, "{}", stdout(&second));
    let again = Results::read(&results_path).unwrap();
    assert_eq!(again.files, results.files);
}

#[test]
fn rules_check_and_explain() {
    let dir = project();
    let check = fire_cli(dir.path(), &["rules", "check", "rules/rules.json"]);
    assert_eq!(code(&check), 0, "{}", stdout(&check));
    assert!(stdout(&check).contains("No problems."));

    let explain = fire_cli(
        dir.path(),
        &[
            "rules",
            "explain",
            "Assets/T_Wall_N.png",
            "--rules",
            "rules/rules.json",
        ],
    );
    assert_eq!(code(&explain), 0);
    let out = stdout(&explain);
    assert!(out.contains("Type: Normal map"), "{out}");
    assert!(out.contains("Mode: Enforce, the type's own"), "{out}");

    dir.write("bad.json", b"{ \"version\": 1 }");
    assert_eq!(
        code(&fire_cli(dir.path(), &["rules", "check", "bad.json"])),
        2
    );

    // The category files are read against fire-cli's catalog.
    let mut file = textures(json!({}), json!([]));
    file["defaults"]["texture.max_sise"] = json!({ "params": { "max": 1024 } });
    write_rules(&dir, &["Assets/**"], json!([]), &file);
    let check = fire_cli(dir.path(), &["rules", "check", "rules/rules.json"]);
    assert_eq!(code(&check), 2, "{}", stdout(&check));
    assert!(
        stdout(&check).contains(
            r#"error: categories/textures.json: defaults.texture.max_sise: fire-cli has no rule "texture.max_sise" for Textures"#
        ),
        "{}",
        stdout(&check)
    );
}

/// Files outside Check, or that a Skip entry takes, aren't checked or reported.
#[test]
fn files_the_rules_skip_are_left_out() {
    let dir = project();
    dir.write("Assets/T_Crate_D.png", &rgb8(400, 400));
    dir.write("Assets/Plugins/T_Lib_D.png", &rgb8(400, 400));
    dir.write("Docs/T_Diagram_D.png", &rgb8(400, 400));
    git(dir.path(), &["add", "."]);

    let staged = fire_cli(
        dir.path(),
        &[
            "check",
            "--staged",
            "--rules",
            "rules/rules.json",
            "--results",
            "results.json",
        ],
    );
    assert_eq!(code(&staged), 1, "{}", stdout(&staged));
    let results = Results::read(&dir.path().join("results.json")).unwrap();
    let paths: Vec<&str> = results.files.iter().map(|f| f.path.as_str()).collect();
    assert_eq!(paths, ["Assets/T_Crate_D.png"], "{}", stdout(&staged));

    let named = fire_cli(
        dir.path(),
        &[
            "check",
            "Assets/Plugins/T_Lib_D.png",
            "Docs/T_Diagram_D.png",
            "--rules",
            "rules/rules.json",
        ],
    );
    let out = stdout(&named);
    assert!(
        out.contains("Assets/Plugins/T_Lib_D.png: left out: the rules skip it (Third-party)"),
        "{out}"
    );
    assert!(
        out.contains("Docs/T_Diagram_D.png: left out: it isn't in the paths the rules check"),
        "{out}"
    );
}

/// `rules catalog` prints the catalog fire-cli was built with, as asset-rules reads it back.
#[test]
fn rules_catalog_prints_every_rule() {
    let dir = TempDir::new();
    let output = fire_cli(dir.path(), &["rules", "catalog"]);
    assert_eq!(code(&output), 0);
    let catalog = Catalog::from_json(&stdout(&output)).expect("its JSON");
    assert_eq!(catalog.tool, "fire-cli");
    assert_eq!(catalog.version.as_deref(), Some(env!("FIRE_VERSION")));
    assert_eq!(catalog.categories[0].id, "textures");
    assert_eq!(catalog.rules.len(), 14);
    assert!(catalog.check(catalog.version.as_deref()).is_empty());
}
