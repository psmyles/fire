//! Fire's identity for its updater, from `product.json` at the repository root (the one place each
//! value is edited): the product name, the version, the homepage (whose GitHub releases are the
//! updates), and `update.asset` / `update.updater` (the installer every release carries, and this
//! exe's name). The exe's name is the package's, so a `product.json` naming another one fails the
//! build here rather than leaving fire.exe looking for an updater that isn't installed.

use std::env;
use std::path::Path;

fn main() {
    let manifest = env::var("CARGO_MANIFEST_DIR").unwrap();
    let path = Path::new(&manifest).join("../../product.json");
    println!("cargo:rerun-if-changed={}", path.display());
    let raw = std::fs::read_to_string(&path)
        .unwrap_or_else(|e| panic!("failed to read {}: {e}", path.display()));
    let json: serde_json::Value = serde_json::from_str(&raw)
        .unwrap_or_else(|e| panic!("{} is not valid JSON: {e}", path.display()));
    let field = |pointer: &str| {
        json.pointer(pointer)
            .and_then(|v| v.as_str())
            .unwrap_or_else(|| panic!("product.json is missing the string field {pointer}"))
            .to_owned()
    };

    let updater = field("/update/updater");
    let package = env::var("CARGO_PKG_NAME").unwrap();
    assert_eq!(
        updater,
        format!("{package}.exe"),
        "product.json's update.updater must be this crate's exe, {package}.exe"
    );

    println!(
        "cargo:rustc-env=FIRE_PRODUCT_NAME={}",
        field("/productName")
    );
    println!("cargo:rustc-env=FIRE_VERSION={}", field("/version"));
    println!("cargo:rustc-env=FIRE_HOMEPAGE={}", field("/homepage"));
    println!(
        "cargo:rustc-env=FIRE_UPDATE_ASSET={}",
        field("/update/asset")
    );
    println!("cargo:rustc-env=FIRE_UPDATE_EXE={updater}");
}
