//! Fire's updater: app-update with Fire's identity.
//!
//! fire.exe calls [`at_launch`] when it opens a window; on an installed copy that writes
//! `system.toml` beside it if it isn't there and starts `fire-update.exe --background`, which waits
//! a little and checks Fire's GitHub releases at most once a day. See app-update's README.

/// Fire, as its updater knows it. Every value comes from `product.json` (build.rs).
pub static APP: app_update::App = app_update::App {
    name: env!("FIRE_PRODUCT_NAME"),
    version: env!("FIRE_VERSION"),
    homepage: env!("FIRE_HOMEPAGE"),
    asset: env!("FIRE_UPDATE_ASSET"),
    updater: env!("FIRE_UPDATE_EXE"),
};

/// Starts the updater in the background, off the calling thread. Does nothing on a dev build, off
/// Windows, or where `system.toml` turns updates off.
pub fn at_launch() {
    app_update::at_launch(&APP);
}
