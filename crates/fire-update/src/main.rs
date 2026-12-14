//! `fire-update.exe`: see the crate's documentation (`lib.rs`) and app-update's README.

fn main() -> std::process::ExitCode {
    app_update::main(&fire_update::APP)
}
