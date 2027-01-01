const COMMANDS: &[&str] = &["pick_file", "print_html", "save_file", "toast"];

fn main() {
    tauri_plugin::Builder::new(COMMANDS)
        .android_path("android")
        .try_build()
        .expect("failed to build Smart Fix Tauri plugin");
}
