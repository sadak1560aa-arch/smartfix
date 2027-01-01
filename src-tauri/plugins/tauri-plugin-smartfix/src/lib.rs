use tauri::{
    plugin::{Builder, TauriPlugin},
    Manager, Runtime,
};

mod commands;
#[cfg(not(mobile))]
mod desktop;
#[cfg(mobile)]
mod mobile;
mod models;

pub(crate) type Result<T> = std::result::Result<T, String>;

#[cfg(not(mobile))]
pub use desktop::SmartFix;
#[cfg(mobile)]
pub use mobile::SmartFix;

pub fn init<R: Runtime>() -> TauriPlugin<R> {
    Builder::new("smartfix")
        .invoke_handler(tauri::generate_handler![
            commands::pick_file,
            commands::print_html,
            commands::save_file,
            commands::toast
        ])
        .setup(|app, api| {
            #[cfg(mobile)]
            let smartfix = mobile::init(app, api).map_err(std::io::Error::other)?;
            #[cfg(not(mobile))]
            let smartfix = desktop::init(app, api).map_err(std::io::Error::other)?;
            app.manage(smartfix);
            Ok(())
        })
        .build()
}
