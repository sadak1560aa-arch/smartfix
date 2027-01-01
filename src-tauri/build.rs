use std::{fs, path::PathBuf};

fn main() {
    let manifest_dir = PathBuf::from(std::env::var("CARGO_MANIFEST_DIR").unwrap());
    let project_root = manifest_dir.parent().expect("project root is missing");
    let web_dist = project_root.join("web-dist");

    fs::create_dir_all(&web_dist).expect("failed to create web asset directory");
    fs::copy(project_root.join("app.html"), web_dist.join("index.html"))
        .expect("failed to copy app.html into the application bundle");
    fs::copy(
        project_root.join("manifest.json"),
        web_dist.join("manifest.json"),
    )
    .expect("failed to copy manifest.json into the application bundle");

    println!(
        "cargo:rerun-if-changed={}",
        project_root.join("app.html").display()
    );
    println!(
        "cargo:rerun-if-changed={}",
        project_root.join("manifest.json").display()
    );
    tauri_build::build();
}
